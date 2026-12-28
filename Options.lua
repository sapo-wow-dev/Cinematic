-- Cinematic settings: a panel under Options > AddOns, also opened with /cine config
local _, ns = ...
local L = ns.L
-- (The disc behind the pages' "?" help icons, soft-edged at its size: Media/make_help_disc.py.
-- On ns, not a local: this file is near Lua's 200-local cap.)
ns.HELP_DISC = "Interface\\AddOns\\" .. (...) .. "\\Textures\\HelpDisc"
-- (Our textures' folder, for art named by the pages: the section bar's icons and dots, FolderTabs.)
ns.TEXTURES = "Interface\\AddOns\\" .. (...) .. "\\Textures\\"

-- The Interface hub's HUD sections, an icon each in their frame's band (2026-11-16): keys, the
-- sections on it (sharing one, as the party frames' two); before, the page in HUBS it's listed
-- right before; section, its band. Each the HUD's banner: a band's banner is when its frames
-- show. (The first is the page's own, ns.OpenOptions("Standard Frames"): HUD, its switch for all
-- of them and no rows; hud = true. The others have no switch of their own: no dot on their icon,
-- and the HUD's off card while it's off.) On ns, made here and not on the HUD page's first
-- build: the messages that send a player to a row's icon (ns.RowWhere, Frames.lua) read it,
-- and the page is built lazily. (B45, 2026-12-16.)
ns.HUD_ICONS = {
	-- (General since 2026-11-16: the hub's first icon, on its own before the groups; its switch still all the HUD's.)
	-- (before = "Standard Frames": first of all; Gamepad's until it moved, 2026-11-17.)
	{ keys = { "hud" }, label = "General", section = "What Shows", before = "Standard Frames", hud = true },
	-- (tabs: one page with the frame's own page's parts, its tabs: ns.ShowInTabs.)
	-- (before: an Interface page; Party & Raid and Action Bars, their looks moved
	-- to the Style hub 2026-11-17, before Personal Resources too, after Unit Frames.)
	{ keys = { "units", "playercast", "highlight" }, label = "Unit Frames", section = "Unit Frames", before = "Personal Resources",
		icon = "Interface\\Icons\\INV_Misc_Head_Human_01",
		tabs = "units" },
	-- (The personal resource display its own icon since 2026-11-17: the HUD's
	-- PRD section, PersonalResources.lua's page at its PRD parts.)
	{ keys = { "prd" }, label = "Personal Resources", section = "Unit Frames", before = "Personal Resources",
		icon = ns.HELP_DISC:gsub("HelpDisc$", "PersonalResources"), tabs = "prd" },
	-- (Party & Raid: one icon, its tabs Party, Raid and Raid Style; Raid's
	-- icon hidden under it, tabOf, picked by its tab: tabIndex.)
	{ keys = { "party", "rsparty" }, label = "Party & Raid", section = "Party & Raid", before = "Personal Resources",
		icon = "Interface\\Icons\\INV_Misc_GroupNeedMore",
		tabs = "party" },
	{ keys = { "raid" }, label = "Party & Raid", section = "Party & Raid", before = "Personal Resources",
		tabs = "party", tabIndex = 2, tabOf = "HUD:party", switchLabel = "Raid" },
	{ keys = { "bars" }, label = "Action Bars", section = "Action Bars", before = "Personal Resources", tabs = "bars",
		icon = "Interface\\Icons\\Ability_DualWield" },
	{ keys = { "chat" }, label = "Chat", section = "Chat", before = "Chat", tabs = "chat",
		icon = "Interface\\Icons\\INV_Scroll_03" },
	{ keys = { "minimap" }, label = "Minimap", section = "Map & Quests", before = "Minimap", tabs = "minimap",
		icon = "Interface\\Icons\\INV_Misc_Map_01" },
	{ keys = { "quests" }, label = "Objective Tracker", section = "Map & Quests", before = "Quest tracker", tabs = "quests",
		-- (A quest giver's "!", drawn sharp at 128 px: Media/make_quest_icon.py, 2026-11-16.)
		icon = ns.HELP_DISC:gsub("HelpDisc$", "QuestTracker") },
	{ keys = { "buffs" }, label = "Buffs & Debuffs", section = "Buffs & Debuffs", before = "Buffs/debuffs", tabs = "buffs",
		icon = "Interface\\Icons\\Spell_Holy_WordFortitude" },
	{ keys = { "combat" }, label = "Timers", section = "Timers", before = "Cooldown Manager", tabs = "timers",
		icon = "Interface\\Icons\\INV_Misc_PocketWatch_01" },
	-- (Their own sections and icons, out of Timers', 2026-11-17.)
	{ keys = { "cdm" }, label = "Cooldown Manager", section = "Cooldown Manager", before = "Cooldown Manager",
		tabs = "cdm", icon = "Interface\\Icons\\Spell_Nature_TimeStop" },
	{ keys = { "swingtimer" }, label = "Swing Timer", section = "Swing Timer", before = "Swing timer",
		tabs = "swing", icon = "Interface\\Icons\\INV_Sword_04" },
	{ keys = { "interface" }, label = "Menus & Info", section = "Menus & Info", last = true, tabs = "interface",
		icon = "Interface\\Icons\\INV_Misc_Bag_07" },
	{ keys = { "other" }, label = "Other Frames in CineMode", section = "What Shows", before = "Standard Frames" },
}

-- Each page is a canvas (registered with the Settings panel) holding a scroll
-- frame; the panel/extrasPanel variables are the scrolling content
-- that the widgets are built on.
local panel, category, extrasPanel
local mainCanvas
local controls = {}   -- widgets that mirror a db key, refreshed on show
-- The pages' builders the login build calls once each (PageMakers.CreateXPanel):
-- on a table, not locals, as this file's main chunk is at Lua's 200 locals
-- (Tools/local-room.py). Once per login: the table lookup costs nothing.
local PageMakers = {}
-- The settings each page's controls show (page content frame -> key -> true),
-- for its "Reset page" button.
local pageKeys = {}
-- The section of its page each setting (and list row) is in: the header or
-- section band last put on the page before it (content frame -> its title,
-- as shown), for the profile modules (ProfileModules.lua).
-- (fixed: a section whose own headers don't start new ones, a camera's on
-- the Camera Settings page.)
local sectionNow, sectionFixed = {}, {}
local sectionsMet = {} -- (each { frame, title }, in the order they're put on their pages)
local function SetSection(parent, title, fixed)
	if parent and type(title) == "string" and title ~= "" and not sectionFixed[parent] then
		sectionNow[parent] = title
		sectionFixed[parent] = fixed
		sectionsMet[#sectionsMet + 1] = { parent, title }
	end
end
local function SectionOf(parent)
	local frame = parent
	while frame and not sectionNow[frame] do frame = frame:GetParent() end
	return frame and sectionNow[frame] or false
end
-- (section: its section when it's moved from elsewhere, else the one it's in.)
-- A control's setting: a db key, or a field ({ get = fn, set = fn(value) }:
-- a setting that's one key or another, as Heal Vision's and the Unit frames
-- Style page's tabs have it).
local function KeyGet(key)
	if type(key) == "table" then return key.get() end
	local db = ns.GetDB()
	-- (A page's switch on in the settings that the player never said yes to, a profile's: off till they turn it on
	-- themselves. ns.switchUnsaid[key] = fn: UI/CursorHide.lua's.)
	local unsaid = ns.switchUnsaid and ns.switchUnsaid[key]
	if unsaid and unsaid() then return false end
	return db and db[key]
end
local function KeyPut(key, value)
	if type(key) == "table" then key.set(value) else ns.GetDB()[key] = value end
end
ns.StyleKeyGet, ns.StyleKeyPut = KeyGet, KeyPut

-- The page a frame's settings count as: its own, or what it's recorded as, all the way up (a Show in table inside a
-- tab: the tab's page. One step up only, Controls' three were no page's, and its Reset left them. Checkup 2026-12-26.)
local function RecordedAs(parent)
	while parent and parent.recordAs do parent = parent.recordAs end
	return parent
end
local function RecordKey(parent, key, section)
	-- (A Look popout's controls count as its page's: StylePages.lua.)
	-- (recordSection: a section of the Tint's pages, TintStyle.lua, under the section its own heading names,
	-- not the page's last heading.)
	local own = parent and parent.recordSection and SectionOf(parent) or nil
	parent = RecordedAs(parent)
	if type(key) == "string" then
		pageKeys[parent] = pageKeys[parent] or {}
		if not pageKeys[parent][key] then
			if section == nil and own then section = own end
			pageKeys[parent][key] = section or SectionOf(parent)
		end
	end
end
-- Pages sharing a list (the Standard Frames columns: Standard Frames, Gamepad,
-- Advanced Frames) reset only their own rows of it (page -> list -> row ->
-- its section, or false).
local pageRows = {}
local function RecordRow(parent, key, row, section)
	-- (A folder tab's rows count as its page's, as RecordKey's settings do: kept
	-- under the tab, Reset page found the list but none of its rows and put the
	-- whole list back, every page's ticks, 2026-12-12.)
	section = section or SectionOf(parent)
	parent = RecordedAs(parent)
	pageRows[parent] = pageRows[parent] or {}
	pageRows[parent][key] = pageRows[parent][key] or {}
	if not pageRows[parent][key][row] then pageRows[parent][key][row] = section end
end
-- Forgets what was recorded under a frame: the Tint's pages are built by one builder, each making the
-- other pages' sections too (never shown), which record into a frame of their own and are dropped
-- here, so only a page's own sections count as its settings. (TintStyle.lua, 2026-12-18.)
function ns.ForgetPageKeys(frame)
	pageKeys[frame] = nil
	pageRows[frame] = nil
end
-- Every page's settings by the page's name (as registered): { keys = key ->
-- section, rows = list -> row -> section, sections = { section... } }, a
-- page's panels counted in it (section: the title of the part of the page
-- it's under, as shown, or false above the first; sections: in the order
-- they're on the page). For the profile modules. Unnamed: under "?".
-- (only: { { canvas = } }, just those pages made first; every one took 6 s at once in the game.)
function ns.PageSettings(only)
	if ns.MakeLazyPages then ns.MakeLazyPages("the page list", only) end
	local pages = {}
	local function Page(content)
		local frame = content
		while frame and not frame.pageName do frame = frame:GetParent() end
		local name = frame and frame.pageName or "?"
		pages[name] = pages[name] or { keys = {}, rows = {}, sections = {} }
		return pages[name]
	end
	for _, met in ipairs(sectionsMet) do
		local sections = Page(met[1]).sections
		local seen = false
		for _, title in ipairs(sections) do seen = seen or title == met[2] end
		if not seen then sections[#sections + 1] = met[2] end
	end
	for content, keys in pairs(pageKeys) do
		local page = Page(content)
		for key, section in pairs(keys) do page.keys[key] = page.keys[key] or section end
	end
	for content, lists in pairs(pageRows) do
		local page = Page(content)
		for key, rows in pairs(lists) do
			page.rows[key] = page.rows[key] or {}
			for row, section in pairs(rows) do page.rows[key][row] = page.rows[key][row] or section end
		end
	end
	return pages
end
local extraRows = {}
local sliderCount = 0

-- Changes a label's font. The game picks the font's alphabet (Cyrillic, say,
-- on an English client) when text is set, so text already there is set again:
-- otherwise it falls back to the Latin font and shows boxes.
local function SetLabelFont(label, font)
	label:SetFontObject(font)
	local text = label:GetText()
	if text and text ~= "" then
		label:SetText("")
		label:SetText(text)
	end
end

-- A control's id for /cine find: its setting's key, or its Show in grid
-- row's (row:<key>) for the controls on one. Nil: none.
function ns.SettingIdOf(widget)
	if type(widget.settingKey) == "string" then return widget.settingKey end
	local parent = widget.GetParent and widget:GetParent()
	local rowId = parent and parent.RowId
	if rowId then
		local ok, id = pcall(rowId)
		if ok and type(id) == "string" then return "row:" .. id end
	end
end
-- (Shift pressed or let go over a setting: its tooltip again, with or
-- without its id.)
do
	local watch = CreateFrame("Frame")
	watch:RegisterEvent("MODIFIER_STATE_CHANGED")
	watch:SetScript("OnEvent", function(_, _, key)
		if key ~= "LSHIFT" and key ~= "RSHIFT" then return end
		local owner = GameTooltip:IsShown() and GameTooltip:GetOwner()
		local onEnter = owner and owner.searchTip and owner:GetScript("OnEnter")
		if onEnter and ns.SettingIdOf(owner) then onEnter(owner) end
	end)
end

local function Tooltip(widget, tip)
	widget.searchTip = tip
	widget:SetScript("OnEnter", function(self)
		-- (liveTip: a tip set since, the HUD page's "?" moving from section to section)
		local text = self.liveTip or tip
		-- A slider's label can run past its bar: the tip goes beyond whichever
		-- ends further right, so it never covers the value.
		local label = self.tooltipLabel
		if label and label:GetRight() and self:GetRight() and label:GetRight() > self:GetRight() then
			GameTooltip:SetOwner(self, "ANCHOR_NONE")
			GameTooltip:SetPoint("BOTTOMLEFT", label, "TOPRIGHT", 8, 0)
		else
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		end
		-- A row label cut short (ns.LabelHover): its full name over the tip.
		local full = self.fullLabel
		if full and full:IsTruncated() then
			GameTooltip:SetText(full:GetText() or "", 1, 0.82, 0)
			GameTooltip:AddLine(text, 1, 1, 1, true)
		else
			GameTooltip:SetText(text, 1, 1, 1, 1, true)
		end
		-- (Shift held: its id, as the command that opens it, to give players.)
		local id = ns.SettingIdOf(self)
		if id and IsShiftKeyDown() then
			GameTooltip:AddLine("/cine find " .. id, 0.6, 0.6, 0.6)
		end
		GameTooltip:Show()
	end)
	widget:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- Hovering a grid row's label (one line, cut short when too long) shows its
-- tip, if any, and its full name while cut short. A name alone goes after a
-- few seconds.
function ns.LabelHover(parent, label, tip)
	local hover = CreateFrame("Frame", nil, parent)
	hover:SetAllPoints(label)
	hover:EnableMouse(true)
	hover.fullLabel = label
	if tip then
		Tooltip(hover, tip)
		return hover
	end
	local shown = 0
	hover:SetScript("OnEnter", function(self)
		if not label:IsTruncated() then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(label:GetText() or "", 1, 1, 1)
		GameTooltip:Show()
		shown = shown + 1
		local this = shown
		C_Timer.After(3, function()
			if this == shown and GameTooltip:GetOwner() == self then GameTooltip:Hide() end
		end)
	end)
	hover:SetScript("OnLeave", function(self)
		shown = shown + 1
		if GameTooltip:GetOwner() == self then GameTooltip:Hide() end
	end)
	return hover
end

-- What the PvP column or box covers, wherever it appears.
local PVP_TIP = L["While you're flagged for PvP, and in battlegrounds and arenas."]

local function Label(parent, font, text)
	local fs = parent:CreateFontString(nil, "OVERLAY", font)
	fs:SetJustifyH("LEFT")
	fs:SetText(text or "")
	-- (Titles and headings: in the style theme's accent.)
	if font and font:find("^GameFontNormal") and ns.ToneText then ns.ToneText(fs) end
	return fs
end

-- A page's intro, kept out of the way: a "?" beside its title shows it on
-- hover (and search still finds its words). Returns a flat anchor under the
-- title (or under, if given) for what goes below; hiding it hides the "?" too.
-- (warn: a warning triangle in place of the "?", for an intro that's a caution.)
local function PageIntro(parent, title, text, under, warn)
	-- (A page's first: its intro, behind the "?" on its card on the CineMode page.)
	if parent.introText == nil then parent.introText = text end
	local first = not parent.pageHelp -- (the page's title's "?": its on/off switch goes past it)
	local anchor = CreateFrame("Frame", nil, parent)
	anchor:SetSize(1, 1)
	anchor:SetPoint("TOPLEFT", under or title, "BOTTOMLEFT", 0, -2)

	local help = CreateFrame("Button", nil, anchor)
	help:SetSize(18, 18)
	help:SetPoint("LEFT", title, "RIGHT", 6, 0)
	-- (Above the title's own frame: a camera section's title is on its header.)
	help:SetFrameLevel(math.max(anchor:GetFrameLevel(), title:GetParent():GetFrameLevel()) + 2)
	if warn then
		local icon = help:CreateTexture(nil, "ARTWORK")
		icon:SetAllPoints()
		icon:SetTexture("Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew")
		icon:SetVertexColor(0.9, 0.9, 0.9)
		help:HookScript("OnEnter", function() icon:SetVertexColor(1, 1, 1) end)
		help:HookScript("OnLeave", function() icon:SetVertexColor(0.9, 0.9, 0.9) end)
	else
		local ring = help:CreateTexture(nil, "BACKGROUND")
		ring:SetAllPoints()
		ring:SetTexture(ns.HELP_DISC)
		ring:SetVertexColor(0.3, 0.3, 0.3, 0.9)
		local mark = help:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		mark:SetPoint("CENTER", 1, 0)
		mark:SetText("?")
		mark.searchSkip = true
		help:HookScript("OnEnter", function() mark:SetTextColor(1, 1, 1) end)
		help:HookScript("OnLeave", function() mark:SetTextColor(1, 0.82, 0) end)
	end
	Tooltip(help, text)
	help.searchNote = text
	help.searchEdges = { top = title, bottom = title, left = title, right = help }
	if first then parent.pageHelp, parent.pageTitle = help, title
	elseif title == parent.pageHelp then parent.pageHelpLast = help end -- (a triangle past the "?": the switch goes past it)
	return anchor
end

local function Header(parent, text, anchor, yOffset)
	SetSection(parent, text)
	local fs = Label(parent, "GameFontNormal", text)
	fs:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, yOffset or -18)
	return fs
end

-- Lays out a column of controls, each below the last, the same way on every
-- page: headers and notes at the column edge, checkboxes 2 left of it (so the
-- box lines up), sliders 2 right and edit boxes 6 right (their borders).
-- ("inline": a slider or dropdown on one line with its name, in an inline stack.)
local STACK_X = { header = 0, label = 0, dropdown = 0, check = -2, slider = 2, box = 6, inline = 0 }
local STACK_GAP = { -- [kind being added][kind above it]
	header = { header = 6, label = 18, dropdown = 18, check = 18, slider = 24, box = 18, inline = 18 },
	label = { header = 6, label = 6, dropdown = 6, check = 8, slider = 14, box = 4, inline = 8 },
	dropdown = { header = 8, label = 6, dropdown = 8, check = 6, slider = 14, box = 8, inline = 8 },
	check = { header = 6, label = 8, dropdown = 8, check = 2, slider = 14, box = 8, inline = 2 },
	slider = { header = 26, label = 26, dropdown = 30, check = 26, slider = 34, box = 30, inline = 26 },
	box = { header = 6, label = 4, dropdown = 8, check = 4, slider = 14, box = 8, inline = 6 },
	inline = { header = 6, label = 8, dropdown = 8, check = 4, slider = 12, box = 6, inline = 4 },
}

-- inline: each slider (and each dropdown given an inlineName) goes on one
-- line with its name, as on Graphics+: the bars lined up past the stack's
-- longest name, each value to its bar's right.
-- Every setting's control, by its key (the first made): how to make it
-- again elsewhere (a camera's Camera Scripts page shows a step's settings
-- under it, ns.SettingControl). And the settings a camera's section leaves
-- out, its script page having them (movedFrom: a section's content -> set of
-- keys; a moved control is made on a hidden frame, out of the layout and of
-- search, so what's done with it after still works).
local settingMakers, movedFrom, movedSink = {}, {}, nil
local function Remember(control, key, make)
	-- (A { get, set } field naming its setting, key = "...": that's its id
	-- for /cine find, as a combined Off-or-amount slider's amount.)
	if type(key) == "table" and type(key.key) == "string" then
		control.settingKey = key.key
		return
	end
	-- (Or noSettingId = true: a theme's, a row's or a wheel's value, no one
	-- setting to find; the offline check leaves it out, ns.SettingIds.)
	if type(key) == "table" and key.noSettingId then control.noSettingId = true end
	if type(key) ~= "string" then return end
	control.settingKey = key
	if not settingMakers[key] then settingMakers[key] = { make = make, control = control } end
end

local function Stack(anchor, kind, inline)
	-- (Inline on every page since 2026-11-15, user: "all sliders same line like
	-- in Graphics+". false keeps a stack's sliders with their names above.)
	local stack = { last = anchor, kind = kind or "header", indent = 0, inline = inline ~= false, rows = {} }
	stack.moved = anchor and anchor.GetParent and movedFrom[anchor:GetParent()] or nil
	local parent = anchor and anchor.GetParent and anchor:GetParent()
	if stack.moved and not stack.moved.noted then
		stack.moved.noted = true
		local note = Label(parent, "GameFontHighlightSmall", L["The rest of its settings are on the Scripts page, under the steps they make: pick this camera there."])
		note:SetWidth(520)
		note:SetJustifyH("LEFT")
		note:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -8)
		stack.last, stack.kind = note, "label"
	end
	-- (A header waits for the first control under it that isn't moved: none,
	-- and it's left out too.)
	local function Moved(control)
		if not (stack.moved and control.settingKey and stack.moved[control.settingKey]) then return false end
		if not movedSink then
			movedSink = CreateFrame("Frame", nil, UIParent)
			movedSink:Hide()
		end
		control:SetParent(movedSink)
		control:ClearAllPoints()
		control.searchLabel = nil
		return true
	end
	-- Puts control below the last one. indent: how far right of the usual
	-- place it sits (children of a checkbox); the next control is placed from it.
	function stack:Add(control, controlKind, indent)
		if Moved(control) then return control end
		if self.moved then self.moved.left = true end -- (its section still has settings: a tab of its own)
		if self.waiting then
			local header = self.waiting
			self.waiting = nil
			header:Show()
			self:Add(header, "header")
		end
		-- (subIndent: a Look panel's sub-settings, set by its rows.Sub.)
		indent = indent or self.subIndent or 0
		local placed = control
		if self.inline and (controlKind == "slider" or control.inlineName) then
			placed = self:InlineRow(control, controlKind)
			controlKind = "inline"
		end
		-- (Under a page's hidden Enable switch, already 14 below the title: no
		-- more gap than a tick's, bar a slider's room for its name.)
		local gap = STACK_GAP[controlKind][self.kind]
		if self.last.hiddenSwitch and controlKind ~= "slider" then gap = math.min(gap, 2) end
		-- (A centered preview's spot: where it'd have been, the column's edge.)
		placed:SetPoint("TOPLEFT", self.last.stackSpot or self.last, "BOTTOMLEFT",
			STACK_X[controlKind] + indent - STACK_X[self.kind] - self.indent, -gap)
		self.last, self.kind, self.indent = placed, controlKind, indent
		return control
	end
	-- The line an inline control sits on, its name at the left.
	function stack:InlineRow(control, controlKind)
		local row = CreateFrame("Frame", nil, control:GetParent())
		row:SetSize(1, 22)
		local name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		name:SetJustifyH("LEFT")
		name:SetPoint("LEFT")
		name:SetText(control.inlineName or control.searchLabel or "")
		name.searchSkip = true
		control.rowName = name
		if controlKind == "slider" then
			control.valueOnly = true
			control:SetWidth(180)
			control.title:ClearAllPoints()
			control.title:SetPoint("LEFT", control, "RIGHT", 10, 0)
			control.searchEdges = { top = control, bottom = control, left = name, right = control.title }		end
		control.rowX = STACK_X[controlKind] -- (a slider's bar sits 2 right of where it's put)
		self.rows[#self.rows + 1] = { row = row, control = control }
		self.nameWidth = math.max(self.nameWidth or 0, name:GetStringWidth())
		control.FitInline = function() self:FitInline() end
		self:FitInline()
		return row
	end
	-- Each inline control just right of the longest name. A slider with
	-- something past its value (control.trailing: its width, a Preview button's)
	-- is made shorter, 100 at least, to keep that on the
	-- page: Spanish's Weather page ran Preview past the page's edge, its long
	-- names pushing the sliders right (the Menu Lab, 2026-12-11). Run as rows
	-- are added, as a page is made.
	function stack:FitInline()
		for _, each in ipairs(self.rows) do
			local control = each.control
			local x = self.nameWidth + 20 + control.rowX
			control:ClearAllPoints()
			control:SetPoint("LEFT", each.row, "LEFT", x, 0)
			if control.trailing then
				local left, right = each.row:GetLeft(), control:GetParent():GetRight()
				if left and right then
					control:SetWidth(math.max(100, math.min(180, math.floor(right - 16 - left - x - control.trailing))))
				end
			end
		end
	end
	function stack:Header(parent, text)
		SetSection(parent, text)
		local header = Label(parent, "GameFontNormal", text)
		if self.moved then
			if self.waiting then self.waiting:Hide() end
			self.waiting = header
			header:Hide()
			return header
		end
		return self:Add(header, "header")
	end
	-- A note in small text, wrapped to width.
	function stack:Note(parent, text, width)
		local note = Label(parent, "GameFontHighlightSmall", text)
		note:SetWidth(width or 270)
		note:SetJustifyV("TOP")
		return self:Add(note, "label")
	end
	-- A note kept behind a "?" beside the header just added (see PageIntro).
	function stack:Help(parent, text)
		self.last, self.kind = PageIntro(parent, self.last.stackSpot or self.last, text), "label"
		return self.last
	end
	-- Carries on from a control placed some other way.
	function stack:Continue(control, controlKind)
		self.last, self.kind, self.indent = control, controlKind, 0
	end
	return stack
end

-- (No warning when names' look is turned off: 2026-12-17, the user: style is
-- per feature now, "if someone turns off names we should turn off its style
-- too. no warning needed". Names off holds Name Style off: LOOK_FEATURE, Core.lua.
-- Before, Options.lua asked first, CINEMATIC_NAMES_OFF, 2026-12-10.)
-- The confirm before a click changes one of the game's own settings (the Respect boxes' Your game
-- options and the NPC names dropdown; the Style page's Game class color asks the same way). apply
-- runs on Accept only; Cancel changes nothing. One dialog, its words given each time (data = apply).
function ns.AskGameSetting(text, apply)
	if not StaticPopupDialogs.CINEMATIC_GAME_SETTING then
		StaticPopupDialogs.CINEMATIC_GAME_SETTING = {
			text = "%s", button1 = ACCEPT or L["Change it"], button2 = CANCEL or L["Cancel"],
			OnAccept = function(_, data) data() end, timeout = 0, whileDead = true, hideOnEscape = true,
		}
	end
	ns.ShowPopup("CINEMATIC_GAME_SETTING", L["Change your game setting?"] .. "\n\n" .. text, nil, apply)
end
-- Asks, then turns off the game's own option a page needs (its ns.GAME_OPTION_PAGES key).
function ns.AskGameOptionOff(page)
	local game = ns.GAME_OPTION_PAGES[page]
	local name = L[game.name]
	ns.AskGameSetting(L["This turns the game's %s off, in the game's own options, for all your characters. You can change it back here or there."]
		:format(name), function()
		if ns.CVarFightStops(game.cvar) then
			ns.Print(L["the game won't change this setting in a fight: try again once it's over"])
		else
			pcall(SetCVar, game.cvar, "0")
		end
		ns.PaintPageSwitches()
	end)
end
-- The game's own option a page needs, ticked in the faint gold "Your game options" frame the
-- plates' Respect boxes have (RespectBox), at the top of the page's Show tab, so the player can
-- turn it off again where they turned it on (2026-12-18: the card had only Turn on). Always
-- ticked: the page is covered by its off card while the setting is off. A click asks first
-- (ns.AskGameSetting), Accept writes it, a fight that protects it writes nothing. Made once with
-- its page; nothing runs after. page: its ns.GAME_OPTION_PAGES key; nil: none on this client.
function ns.GameOptionFrame(parent, page, width)
	local game = ns.GAME_OPTION_PAGES and ns.GAME_OPTION_PAGES[page]
	if not game or GetCVar(game.cvar) == nil then return nil end
	local group = CreateFrame("Frame", nil, parent)
	group:SetSize(width or 360, 54)
	ns.CardBox(group, { 1, 0.82, 0, 0.04 }, { 0.42, 0.35, 0.12, 1 }, 10)
	local caption = Label(group, "GameFontNormalSmall", L["Your game options"])
	caption:SetPoint("TOPLEFT", group, "TOPLEFT", 10, -6)
	caption.searchSkip = true
	local name = L[game.name]
	local check = ns.SkinCheck(CreateFrame("CheckButton", nil, group, "UICheckButtonTemplate"))
	check:SetSize(22, 22)
	check:SetPoint("TOPLEFT", group, "TOPLEFT", 12, -27)
	check.searchSkip, check.noSettingId = true, true
	check:SetChecked(true)
	local text = Label(group, "GameFontHighlightSmall", name)
	text:SetPoint("LEFT", check, "RIGHT", 4, 0)
	text.searchSkip = true
	check:SetScript("OnClick", function(self)
		self:SetChecked(true) -- (stays ticked: the page goes behind its card once it's off)
		ns.AskGameOptionOff(page)
	end)
	check:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(name, 1, 1, 1)
		GameTooltip:AddLine(L["Your own setting, as in the game's options window."], nil, nil, nil, true)
		GameTooltip:Show()
	end)
	check:SetScript("OnLeave", function() GameTooltip:Hide() end)
	group.check = check
	ns.gameOptionFrames = ns.gameOptionFrames or {} -- (the tests' handle: Tools/offline/offcardfight.lua)
	ns.gameOptionFrames[page] = group
	return group
end
-- The same gold frame for Track Quest POIs, on the Minimap page's Show tab (WoW Forever,
-- UI/NodeSweep.lua: the game's tracking menu leaves it out). The game's real state, ticked or
-- not; a click asks first. Read only as the page refreshes. nil: not on this client.
function ns.QuestPOIFrame(parent, width)
	if not (ns.isForever and ns.QuestPOIs) then return nil end
	local group = CreateFrame("Frame", nil, parent)
	group:SetSize(width or 360, 54)
	ns.CardBox(group, { 1, 0.82, 0, 0.04 }, { 0.42, 0.35, 0.12, 1 }, 10)
	local caption = Label(group, "GameFontNormalSmall", L["Your game options"])
	caption:SetPoint("TOPLEFT", group, "TOPLEFT", 10, -6)
	caption.searchSkip = true
	local check = ns.SkinCheck(CreateFrame("CheckButton", nil, group, "UICheckButtonTemplate"))
	check:SetSize(22, 22)
	check:SetPoint("TOPLEFT", group, "TOPLEFT", 12, -27)
	check.searchSkip, check.noSettingId = true, true
	local text = Label(group, "GameFontHighlightSmall", "Track Quest POIs")
	text:SetPoint("LEFT", check, "RIGHT", 4, 0)
	text.searchSkip = true
	local name = "Track Quest POIs" -- (the game's own, in your language, once its list answers)
	group.Refresh = function()
		local on, gameName = ns.QuestPOIs()
		if gameName then name = gameName end
		text:SetText(name)
		check:SetChecked(on == true)
		check:SetEnabled(on ~= nil)
	end
	check:SetScript("OnClick", function(self)
		-- (Asks first: the box stays as it was till Accept.)
		local want = self:GetChecked() and true or false
		self:SetChecked(not want)
		ns.AskGameSetting((want and L["This turns %s on: your quest areas show on the minimap."]
			or L["This turns %s off: your quest areas leave the minimap. You can turn it back on here."])
			:format(name), function()
			ns.SetQuestPOIs(want)
			group.Refresh()
		end)
	end)
	check:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(name, 1, 1, 1)
		GameTooltip:AddLine(L["Shows the quest areas on the minimap."], nil, nil, nil, true)
		GameTooltip:Show()
	end)
	check:SetScript("OnLeave", function() GameTooltip:Hide() end)
	group.check = check
	ns.questPOIFrame = group -- (the tests' handle: Dev/QuestTrackOwedTest.lua)
	group.Refresh()
	return group
end
local function Check(parent, key, label, tip, onChange)
	local cb = ns.SkinCheck(CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate"))
	cb:SetSize(26, 26)
	local text = cb.Text or cb.text
	if not text then
		text = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		text:SetPoint("LEFT", cb, "RIGHT", 2, 0)
	end
	cb.labelText = text -- (its label, whichever made it: the template's or ours. Checkup 2026-12-11)
	text:SetFontObject("GameFontHighlight")
	text:SetText(label)
	if tip then Tooltip(cb, tip) end
	cb.searchLabel = label
	cb.searchEdges = { top = cb, bottom = cb, left = cb, right = text }

	cb:SetScript("OnClick", function(self)
		local value = self:GetChecked() and true or false
		if onChange then onChange(value) else KeyPut(key, value) end
	end)
	cb.Refresh = function(self) self:SetChecked(KeyGet(key)) end
	cb.settingKey = key -- (ns.FlipSettingKey: a folder tab's right-click)
	controls[#controls + 1] = cb
	RecordKey(parent, key)
	Remember(cb, key, function(where, changed)
		return Check(where, key, label, tip, function(value)
			if onChange then onChange(value) else KeyPut(key, value) end
			changed(value)
		end)
	end)
	return cb
end

-- A labelled slider. `scale` converts between stored and shown values
-- (letterbox size is stored as a fraction but shown as a percent).
local function Slider(parent, key, label, minV, maxV, step, fmt, scale, onChange)
	scale = scale or 1
	RecordKey(parent, key)
	sliderCount = sliderCount + 1
	local name = "CinematicOptionsSlider" .. sliderCount
	local ok, slider = pcall(CreateFrame, "Slider", name, parent, "OptionsSliderTemplate")
	if not ok then
		-- Fallback for clients without the template.
		slider = CreateFrame("Slider", name, parent)
		slider:SetOrientation("HORIZONTAL")
		slider:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
		local bg = slider:CreateTexture(nil, "BACKGROUND")
		bg:SetColorTexture(0, 0, 0, 0.5)
		bg:SetPoint("LEFT", 0, 0)
		bg:SetPoint("RIGHT", 0, 0)
		bg:SetHeight(6)
	end
	slider:SetSize(200, 16)
	-- (A range below 0 runs from 0 on the slider itself, moved back as it's
	-- read: dragging the game's slider from -40 to 40 skipped 0.)
	local offset = minV < 0 and -minV or 0
	slider:SetMinMaxValues(minV + offset, maxV + offset)
	slider:SetValueStep(step)
	if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end

	-- Hide the template's own min/max/title text; we draw a single label.
	for _, suffix in ipairs({ "Low", "High", "Text" }) do
		local fs = slider[suffix] or _G[name .. suffix]
		if fs then fs:Hide() end
	end
	ns.SkinSlider(slider) -- (the menu look: Skin.lua)
	ns.PadSliderSteps(slider) -- (the gamepad UI on: a - and a + the cursor can stand on)

	local title = Label(slider, "GameFontHighlight")
	title:SetPoint("BOTTOMLEFT", slider, "TOPLEFT", 0, 4)
	slider.tooltipLabel = title
	if label ~= "" then
		slider.searchLabel = label
		slider.searchEdges = { top = title, bottom = slider, left = slider, right = slider }
	else
		title.searchSkip = true -- (just the value; its label is drawn beside it)
	end

	local function UpdateTitle(value)
		local shown = (slider.valueColor or "|cffffd100") .. (type(fmt) == "function" and fmt(value) or fmt:format(value)) .. "|r"
		title:SetText((label == "" or slider.valueOnly) and shown or label .. ": " .. shown)
	end
	slider.title = title
	-- The widest its value can read (its words at each step, 200 at most), in
	-- its value's font: for what goes past it to make room (a
	-- Preview button: 58 had room for "100%", Spanish's "Desactivado" ran under
	-- them, the Menu Lab 2026-12-11). Asked once, as a page is made.
	function slider.WidestValue()
		local saved, widest = title:GetText(), 0
		local count = math.min(math.floor((maxV - minV) / step + 0.5), 200)
		for i = 0, count do
			local value = math.min(maxV, minV + i * step)
			local ok, text
			if type(fmt) == "function" then ok, text = pcall(fmt, value) else ok, text = pcall(string.format, fmt, value) end
			if ok and text then
				title:SetText(tostring(text))
				widest = math.max(widest, title:GetStringWidth() or 0)
			end
		end
		title:SetText(saved)
		return widest
	end

	slider:SetScript("OnValueChanged", function(self, value)
		value = math.floor((value - offset) / step + 0.5) * step
		UpdateTitle(value)
		if self.refreshing then return end
		if type(key) == "table" then
			key.set(value / scale)
		else
			ns.GetDB()[key] = value / scale
		end
		if onChange then onChange(value) end
	end)
	slider.Refresh = function(self)
		-- (No value saved (a key added since, a profile without it): its
		-- default, else the slider's least, not an "arithmetic on nil" error
		-- that broke the page's Refresh. Audit 2026-11-22.)
		local raw = type(key) == "table" and key.get() or ns.GetDB()[key]
		if type(raw) ~= "number" then
			raw = tonumber(raw) or (type(key) ~= "table" and tonumber(ns.DEFAULTS[key])) or minV / scale
		end
		local value = raw * scale
		self.refreshing = true
		self:SetValue(value + offset)
		self.refreshing = false
		UpdateTitle(value)
	end
	controls[#controls + 1] = slider
	Remember(slider, key, function(where, changed)
		return Slider(where, key, label, minV, maxV, step, fmt, scale, function(value)
			if onChange then onChange(value) end
			changed(value)
		end)
	end)
	return slider
end

-- A line of small number boxes, each with its name before it, in place of
-- a slider each (the Nameplate Style page's W and H boxes): the mouse wheel
-- steps a box, or a number's typed and Enter pressed. `scale` and `fmt` as
-- Slider's; a name may be blank (the box beside the one before); unit: a
-- word after the box (sec), the number alone in it. Without one, a
-- slider's fmt ("%d%%", "%.2fs") is split so: the number in the box, the
-- rest after it. key: a setting's name, or { get, set } as Slider's.
local function BoxLine(parent)
	local line = CreateFrame("Frame", nil, parent)
	line:SetSize(10, 22)
	local right = 0
	function line.Box(_, label, key, minV, maxV, step, fmt, scale, tip, onChange, width, unit)
		scale = scale or 1
		RecordKey(parent, key)
		if type(fmt) == "string" and not unit then
			local number, after = fmt:match("^(%%[%d%.]*[df])%s*(.*)$")
			if number and after ~= "" then
				fmt, unit = number, (after:gsub("%%%%", "%%"))
			end
		end
		local name = Label(line, "GameFontHighlight", label)
		name:SetPoint("LEFT", line, "LEFT", right, 0)
		name.searchSkip = true
		local box = ns.SkinEditBox(CreateFrame("EditBox", nil, line, "InputBoxTemplate"))
		-- (A box that shows words, "With the UI" at 0: as many letters and as
		-- wide as its longest, in the box's own font; the cap of 6 cut it to "With t".)
		local letters = 6
		if type(fmt) == "function" then
			local measure = line:CreateFontString(nil, "ARTWORK")
			local font, size, flags = box:GetFont()
			if font then measure:SetFont(font, size, flags) else measure:SetFontObject("ChatFontNormal") end
			local count = math.min(math.floor((maxV - minV) / step + 0.5), 200)
			for i = 0, count do
				local ok, text = pcall(fmt, math.min(maxV, minV + i * step))
				if ok and text then
					text = tostring(text)
					letters = math.max(letters, #text) -- (bytes: never fewer than its letters)
					measure:SetText(text)
					width = math.max(width or 36, math.ceil(measure:GetStringWidth() or 0) + 14)
				end
			end
			measure:Hide()
		end
		box:SetSize(width or 36, 20)
		box:SetPoint("LEFT", name, "RIGHT", label ~= "" and 8 or 0, 0)
		box:SetAutoFocus(false)
		box:SetJustifyH("RIGHT")
		box:SetMaxLetters(letters)
		box:EnableMouseWheel(true)
		box.searchLabel = label
		-- (its id, as Remember gives a checkbox: the Why window's links, /cine find <key>; a { get, set }
		-- field's key = "...")
		box.settingKey = type(key) == "table" and key.key or key
		box.noSettingId = type(key) == "table" and key.noSettingId or nil
		right = right + (label ~= "" and name:GetStringWidth() + 8 or 0) + (width or 36) + 18
		if unit then
			local after = Label(line, "GameFontHighlight", unit)
			after:SetPoint("LEFT", box, "RIGHT", 4, 0)
			after.searchSkip = true
			box.unitLabel = after
			right = right + after:GetStringWidth() + 4
		end
		-- (Found by search: its page scrolls to it and it glows.)
		box.searchEdges = { top = box, bottom = box, left = name, right = box.unitLabel or box }
		line:SetWidth(right)
		-- (Greyed, the box and its words dim: a disabled box alone looks the same.)
		local setEnabled = box.SetEnabled
		function box.SetEnabled(self, enabled)
			if setEnabled then setEnabled(self, enabled) end
			local alpha = enabled and 1 or 0.5
			self:SetAlpha(alpha)
			name:SetAlpha(alpha)
			if self.unitLabel then self.unitLabel:SetAlpha(alpha) end
		end
		local function Now()
			local value = type(key) == "table" and key.get() or ns.GetDB()[key]
			return (value or 0) * scale
		end
		local percent = scale == 100 or (unit and unit:match("^%%"))
		-- (A % box shows a typed 3.25 as 3.25%, whole numbers as before.)
		local function Shown(value)
			if type(fmt) == "function" then return fmt(value) end
			if percent and math.abs(value - math.floor(value + 0.5)) > 1e-6 then
				local text = ("%.2f"):format(value):gsub("0+$", ""):gsub("%.$", "")
				return (fmt:gsub("%%[%d%.]*[df]", "%%s", 1)):format(text)
			end
			return fmt:format(value)
		end
		-- (A typed number is kept as typed, to the decimals the box shows,
		-- not snapped to step; a % box keeps two decimals (3.2%), whichever
		-- it shows; a % box's wheel moves 1% a time.)
		local exact = step
		if type(fmt) == "string" then
			local decimals = fmt:match("%%[%d]*%.(%d)f")
			exact = fmt:match("%%[%d]*d") and 1 or decimals and 10 ^ -tonumber(decimals) or step
			exact = math.min(exact, step)
		end
		if percent then exact = math.min(exact, 0.01) end
		local wheelStep = percent and math.min(1, step) or step
		local function Set(value)
			value = math.max(minV, math.min(maxV, math.floor(value / exact + 0.5) * exact))
			if type(key) == "table" then
				key.set(value / scale)
			else
				ns.GetDB()[key] = value / scale
			end
			box:SetText(box:HasFocus() and tostring(value) or Shown(value))
			box.edited = nil
			if onChange then onChange(value) end
		end
		box:SetScript("OnMouseWheel", function(self, delta)
			if not self:IsEnabled() then return end
			-- (From a typed 3.2%, the wheel goes to 4% or 3%, back on the steps.)
			local steps = Now() / wheelStep
			local near = math.floor(steps + 0.5)
			if math.abs(steps - near) > 1e-6 then
				Set((delta > 0 and math.ceil(steps) or math.floor(steps)) * wheelStep)
			else
				Set(Now() + delta * wheelStep)
			end
		end)
		box:SetScript("OnEditFocusGained", function(self)
			self:SetText(tostring(math.floor(Now() / exact + 0.5) * exact))
			self:HighlightText()
			self.edited = nil
		end)
		-- (Only a number typed in it is saved on leaving it.)
		box:SetScript("OnTextChanged", function(self, typed)
			if typed then self.edited = true end
		end)
		box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
		box:SetScript("OnEscapePressed", function(self)
			self.cancelled = true
			self:ClearFocus()
		end)
		box:SetScript("OnEditFocusLost", function(self)
			local typed = tonumber((self:GetText():match("%-?[%d%.]+")))
			if typed and self.edited and not self.cancelled then
				Set(typed)
			end
			self.cancelled, self.edited = nil, nil
			self:SetText(Shown(Now()))
		end)
		box.Refresh = function(self)
			if not self:HasFocus() then self:SetText(Shown(Now())) end
		end
		controls[#controls + 1] = box
		Tooltip(box, tip or L["Scroll the mouse wheel over it, or type a number and press Enter."])
		return box, name
	end
	-- A "show below" box (Health & Resources, Heal Vision): each share as "up
	-- while under it" (< 50%), not full as < 100%, 0 Off and the top step
	-- Always. Its steps (wheel): 0 Off, 1-98 a share, 99 not full (saved as
	-- notFull: 0.99 or 0.999, as its page reads it), 100 Always (saved 1).
	-- Typed: 100 (or 99) not full, "a..." Always, "o..." or 0 Off. field: a
	-- setting's name or { get, set } as Box's; onChange(step). calm (Health &
	-- Resources): the saved share for "not full, only during Calm Timer", a
	-- step of its own after not full (< 100% Calm; Always moves to 101).
	local NOT_FULL_STEP = 99
	local function Trim(step)
		return (("%.2f"):format(step):gsub("0+$", ""):gsub("%.$", ""))
	end
	function line.ShareBox(_, field, tip, onChange, notFull, width, calm)
		local get = type(field) == "table" and field.get or function() return ns.GetDB()[field] end
		local set = type(field) == "table" and field.set or function(value) ns.GetDB()[field] = value end
		local CALM_STEP = calm and NOT_FULL_STEP + 1 or nil
		local ALWAYS_STEP = calm and NOT_FULL_STEP + 2 or NOT_FULL_STEP + 1
		local function StepOf(share)
			share = tonumber(share) or 0
			if share >= 1 then return ALWAYS_STEP end
			if calm and math.abs(share - calm) < 1e-6 then return CALM_STEP end
			if share >= 0.99 - 1e-6 then return NOT_FULL_STEP end
			return share * 100
		end
		local function ShareOf(step)
			if step >= ALWAYS_STEP then return 1 end
			if calm and step >= CALM_STEP then return calm end
			if step >= NOT_FULL_STEP then return notFull end
			return math.max(0, step) / 100
		end
		local function Text(step)
			if step <= 0 then return L["Off"] end
			if step >= ALWAYS_STEP then return L["Always"] end
			if calm and step >= CALM_STEP then return L["< 100% Calm"] end
			if step >= NOT_FULL_STEP then return "< 100%" end
			return ("< %s%%"):format(Trim(step))
		end
		local box = line:Box("", {
			get = function() return StepOf(get()) / 100 end,
			set = function(value) set(ShareOf(value * 100)) end,
		}, 0, ALWAYS_STEP, 1, Text, 100, tip, onChange, width or 56)
		box:SetMaxLetters(12) -- (< 3.25%, and the words in other languages)
		if type(field) == "string" then
			RecordKey(parent, field)
			box.settingKey = field
		elseif type(field.key) == "string" then
			box.settingKey = field.key
		end
		-- (Typing starts from the number or word the box shows; typed words too.)
		box:SetScript("OnEditFocusGained", function(self)
			local step = StepOf(get())
			self:SetText(step <= 0 and "0" or step >= ALWAYS_STEP and L["Always"]
				or calm and step >= CALM_STEP and L["< 100% Calm"] or step >= NOT_FULL_STEP and "100" or Trim(step))
			self:HighlightText()
			self.edited = nil
		end)
		box:SetScript("OnEditFocusLost", function(self)
			local step
			if self.edited and not self.cancelled then
				local text = self:GetText():lower()
				local always, off = ns.Utf8Left(L["Always"]:lower(), 2), ns.Utf8Left(L["Off"]:lower(), 2)
				local calmWord = ns.Utf8Left(L["Calm"]:lower(), 2)
				local number = tonumber((text:match("[%d%.]+")))
				if text:find("^%s*a") or text:find("^%s*" .. always, 1) then
					step = ALWAYS_STEP
				elseif text:find("^%s*o") or text:find("^%s*" .. off, 1) then
					step = 0
				elseif calm and (text:find("^%s*c") or text:find(calmWord, 1, true)) then
					step = CALM_STEP
				elseif number then
					step = number >= NOT_FULL_STEP and NOT_FULL_STEP or math.max(0, math.min(98, number))
				end
			end
			if step then
				set(ShareOf(step))
				if onChange then onChange(step) end
			end
			self.cancelled, self.edited = nil, nil
			self:SetText(Text(StepOf(get())))
		end)
		-- An arrow on its right: Always, < 100% (and < 100% Calm) and Off one
		-- click away (the wheel and typing hid them). No menus on the client:
		-- each click moves to the next.
		local arrow = CreateFrame("Button", nil, line)
		arrow:SetSize(18, 18)
		arrow:SetPoint("LEFT", box, "RIGHT", 2, 0)
		arrow:SetNormalTexture("Interface\\Buttons\\UI-ScrollBar-ScrollDownButton-Up")
		arrow:SetPushedTexture("Interface\\Buttons\\UI-ScrollBar-ScrollDownButton-Down")
		arrow:SetDisabledTexture("Interface\\Buttons\\UI-ScrollBar-ScrollDownButton-Disabled")
		arrow:SetHighlightTexture("Interface\\Buttons\\UI-ScrollBar-ScrollDownButton-Highlight", "ADD")
		line:SetWidth(line:GetWidth() + 20)
		local function Pick(step)
			set(ShareOf(step))
			box:Refresh()
			if onChange then onChange(step) end
		end
		local PICKS = { { ALWAYS_STEP, L["Always"] }, { NOT_FULL_STEP, L["< 100% (not full)"] } }
		if calm then PICKS[#PICKS + 1] = { CALM_STEP, L["< 100% Calm (not full, only during Calm Timer)"] } end
		PICKS[#PICKS + 1] = { 0, L["Off"] }
		arrow:SetScript("OnClick", function(self)
			if box:HasFocus() then box:ClearFocus() end
			if MenuUtil and MenuUtil.CreateContextMenu then
				ns.ContextMenu(self, function(_, root)
					for _, pick in ipairs(PICKS) do
						root:CreateRadio(pick[2], function() return StepOf(get()) == pick[1] end,
							function() Pick(pick[1]) end)
					end
				end)
				return
			end
			local now, next = StepOf(get()), 1
			for i, pick in ipairs(PICKS) do
				if pick[1] == now then next = i % #PICKS + 1 end
			end
			Pick(PICKS[next][1])
		end)
		Tooltip(arrow, calm and L["Pick Always, < 100%, < 100% Calm or Off, or scroll over the box for other percentages."]
			or L["Pick Always, < 100% or Off, or scroll over the box for other percentages."])
		-- (Greyed with its box.)
		local setEnabled = box.SetEnabled
		function box.SetEnabled(self, enabled)
			setEnabled(self, enabled)
			arrow:SetEnabled(enabled and true or false)
			arrow:SetAlpha(enabled and 1 or 0.5)
		end
		box.arrow = arrow
		return box
	end
	-- A round pick before the next box (its name first, if any): ticked
	-- while setting key is value, a click sets it (onPick(value) after: the
	-- box's number filled in, say). Two on a line: one or the other.
	function line.Pick(_, label, key, value, tip, onChange, onPick)
		RecordKey(parent, key)
		local name = Label(line, "GameFontHighlight", label or "")
		name:SetPoint("LEFT", line, "LEFT", right, 0)
		name.searchSkip = true
		local hasName = label and label ~= ""
		local ok, pick = pcall(CreateFrame, "CheckButton", nil, line, "UIRadioButtonTemplate")
		if ok and pick then
			ns.SkinCheck(pick, true)
		else
			pick = ns.SkinCheck(CreateFrame("CheckButton", nil, line, "UICheckButtonTemplate"))
		end
		pick:SetSize(18, 18)
		-- (line.nameWidth: names at least so wide, lines of picks lined up.)
		local nameWidth = hasName and math.max(name:GetStringWidth(), line.nameWidth or 0) + 8 or 0
		pick:SetPoint("LEFT", line, "LEFT", right + nameWidth, 0)
		-- (The box after it clear of it: an input box's art reaches out left.)
		right = right + nameWidth + 18 + 12
		line:SetWidth(right)
		pick.searchLabel = hasName and label or nil
		pick.settingKey = key
		pick.sweepValue = value -- (/cine debug sweep: one of a set of picks, Dev/Sweep.lua)
		pick:SetScript("OnClick", function()
			ns.GetDB()[key] = value
			if onPick then onPick(value) end
			if onChange then onChange(value) end
		end)
		local setEnabled = pick.SetEnabled
		function pick.SetEnabled(self, enabled)
			if setEnabled then setEnabled(self, enabled) end
			self:SetAlpha(enabled and 1 or 0.5)
			name:SetAlpha(enabled and 1 or 0.5)
		end
		pick.Refresh = function(self)
			self:SetChecked(ns.GetDB()[key] == value)
		end
		controls[#controls + 1] = pick
		if tip then Tooltip(pick, tip) end
		return pick, name
	end
	-- (Room for a frame of its own between two boxes, px wide: the Letterbox
	-- page's link. Gives where it starts, from the line's left.)
	function line.Gap(_, px)
		local at = right
		right = right + px
		line:SetWidth(right)
		return at
	end
	return line
end

-- Greys a control out unless test(db) holds (checkbox labels dim too).
local function GreyUnless(control, test)
	control.greyTest = test -- (for ns.SettingControl)
	local refresh = control.Refresh
	control.Refresh = function(self)
		refresh(self)
		local enabled = test(ns.GetDB())
		if self.SetEnabled then self:SetEnabled(enabled) end
		local label = self.Text or self.text
		if label and self.GetObjectType and self:GetObjectType() == "CheckButton" then
			SetLabelFont(label, enabled and "GameFontHighlight" or "GameFontDisable")
		elseif self.title and self.GetObjectType and self:GetObjectType() == "Slider" then
			SetLabelFont(self.title, enabled and "GameFontHighlight" or "GameFontDisable")
		end
		if self.rowName then -- (an inline stack's row name)
			SetLabelFont(self.rowName, enabled and "GameFontHighlight" or "GameFontDisable")
		end
	end
end

-- The pages' master switches (handle<...>; see PageSwitch): page content ->
-- { key, check }. While one is off, every other control on its page greys
-- out, keeping its value; switched on, each is back as its own settings say.
local pageSwitches = {}
ns.pageSwitches = pageSwitches -- (Tools/offline/tabswitchdupes.lua: which in-page switch a tab's switch repeats)
-- Whether a switch, or one on a frame around its own (a tab's inside its
-- page, 2026-11-17), is off: each with every switch it's under.
local function SwitchHeldOff(switch)
	local db = ns.GetDB()
	local each = switch
	for _ = 1, 6 do
		if not each then return false end
		if not db[each.key] or ns.MasterOff(each.key) or (each.gate and not ns.PageOn(each.gate)) then return true end
		if each.outer == nil then
			local frame = each.frame and each.frame:GetParent()
			while frame and not pageSwitches[frame] do frame = frame:GetParent() end
			each.outer = frame and pageSwitches[frame] or false
		end
		each = each.outer or nil
	end
	return false
end
local function SwitchOf(control)
	if control.pageSwitch == nil then
		local frame = control:GetParent()
		while frame and not pageSwitches[frame] do
			frame = frame:GetParent()
		end
		control.pageSwitch = frame and pageSwitches[frame] or false
	end
	return control.pageSwitch
end

-- (Dev copy: how long each control's refresh took, the slowest kept for
-- PageShown's timing line. ns.pageTiming: { count, slowest = { {ms, name} } }.)
local function ControlName(control)
	return control.debugName or control.searchLabel
		or (control.GetObjectType and control:GetObjectType()) or "?"
end
-- One control as its setting is now (timing: the dev copy's, as Refresh's).
local function RefreshControl(control, timing)
	local started = timing and debugprofilestop()
	local switch = control.SetEnabled and SwitchOf(control)
	if switch and switch.check ~= control then
		-- (Enabled first, so its own greying decides; then off with the switch.)
		local label = control.GetObjectType and control:GetObjectType() == "CheckButton"
			and (control.Text or control.text)
		if label then
			control.baseFont = control.baseFont or label:GetFontObject() or "GameFontHighlight"
			SetLabelFont(label, control.baseFont)
		end
		control:SetEnabled(true)
		control:Refresh()
		-- (Off with any switch it's under, every level up: ns.MasterOff; and
		-- with the picked tab's, a page whose tabs share its controls.)
		if SwitchHeldOff(switch) then
			control:SetEnabled(false)
			if label then SetLabelFont(label, "GameFontDisable") end
		end
	else
		-- (A page's switch greys with the one it's under: a vision's with Enable Visions.)
		local master = switch and ns.PageSwitchOf(switch.key)
		local label = master and (control.Text or control.text)
		local held = switch and ns.MasterOff(switch.key)
		if label then
			control.baseFont = control.baseFont or label:GetFontObject() or "GameFontHighlight"
			SetLabelFont(label, control.baseFont)
			control:SetEnabled(true)
		end
		control:Refresh()
		if held then
			control:SetEnabled(false)
			if label then SetLabelFont(label, "GameFontDisable") end
		end
	end
	if timing then
		local ms = debugprofilestop() - started
		if ms > 1 then
			local slowest = timing.slowest
			slowest[#slowest + 1] = { ms, ControlName(control) }
			table.sort(slowest, function(a, b) return a[1] > b[1] end)
			slowest[6] = nil
		end
	end
end

-- The settings page a control is on (RegisterSubpage marks them), or nil:
-- not on one (the welcome window's, a popup's).
local function PageOf(control)
	if control.onSettingsPage then return control.onSettingsPage end
	-- (A plain table's owner: the frame it lays out, so it's skipped with it.)
	local frame = control.GetParent and control:GetParent() or control.owner
	while frame and not frame.pageWatch do
		frame = frame:GetParent()
	end
	control.onSettingsPage = frame -- (not kept when nil: its page may not be registered yet)
	return frame
end

-- A control on no settings page, its parent hidden: refreshed as that shows
-- (once, however many Refreshes passed it by).
local function StaleTillShown(control, parent)
	control.staleTillShown = true
	if parent.staleControls then
		parent.staleControls[control] = true
		return
	end
	parent.staleControls = { [control] = true }
	parent:HookScript("OnShow", function(self)
		for each in pairs(self.staleControls) do
			self.staleControls[each] = nil
			if each.staleTillShown then
				each.staleTillShown = nil
				RefreshControl(each)
			end
		end
	end)
end

-- Every control as its setting is now. Only the pages on screen: a page out
-- of sight is marked stale and refreshed as it comes into view (its
-- pageWatch), as a switch of profile refreshing them all took ~130 ms.
local function Refresh()
	if not ns.GetDB() then return end
	local timing = (ns.isDev or ns.pageRun) and { count = #controls, refreshed = 0, slowest = {} }
	ns.pageTiming = timing
	for _, control in ipairs(controls) do
		local page = PageOf(control)
		local parent = not page and (control.GetParent and control:GetParent() or control.owner)
		-- (On a page shown, but in a part of it that's hidden: the HUD's other
		-- sections, a tab not picked. Refreshed as that part shows, 2026-11-16:
		-- each HUD icon refreshed all 147 rows, ~20 ms.)
		local hiddenPart
		if page and page:IsVisible() and control.GetParent then
			local at = control:GetParent()
			while at and at ~= page and not hiddenPart do
				if at.IsShown and not at:IsShown() then hiddenPart = at end
				at = at.GetParent and at:GetParent() or nil
			end
		end
		if page and not page:IsVisible() then
			page.stale = true
		elseif hiddenPart then
			StaleTillShown(control, hiddenPart)
		elseif parent and not parent:IsVisible() then
			-- (On no settings page and out of sight (the Customize window's, a
			-- popup's): refreshed as its parent shows. ~400 of these refreshed on
			-- every page opened took 20-35 ms.)
			StaleTillShown(control, parent)
		else
			if page then page.stale = nil end -- (refreshed now: its pageWatch needn't again)
			control.staleTillShown = nil
			RefreshControl(control, timing)
			if timing then timing.refreshed = timing.refreshed + 1 end
		end
	end
	if ns.PaintPageSwitches then ns.PaintPageSwitches() end -- (the hub icons' Off marks)
	if ns.PaintHeaderSwitches then ns.PaintHeaderSwitches() end -- (the switches by page titles)
	-- (A look's feature switched: its look goes or comes back now, Core.lua's LOOK_FEATURE.)
	if ns.LookFeaturesChanged() and ns.RefreshAllStyles then ns.Guard(ns.RefreshAllStyles) end
end

-- A page's master switch at the top (below anchor): "CineMode <page>". Not
-- shown: a right-click on the page's icon (or folder tab) flips it, and the
-- icon says whether it's on. (Kept, 1 high, for the page's layout and greying.)
-- Shown instead: an On/Off switch right of the page's title, past its "?"
-- (and before a Style link there, moved along), the same as that right-click.
-- Made as the page first shows, its title's parts all there by then.
-- The one on/off switch look, the CineMode page's (its rows' pills): a green track with a round
-- knob at the right while on, dark with a grey knob at the left while off, no words. The user
-- 2026-11-26: "we should start standardizing our on off switches. make them look like the main
-- cinemode menus". MakeSwitchLook(button) once (32 x 16), PaintSwitchLook(button, on, dim).
do
-- (Not the group finder eye's olive greens: tried 2026-12-08, the user,
-- "gross looking".)
local SWITCH_ON_TRACK, SWITCH_ON_EDGE = { 0.23, 0.56, 0.29 }, { 0.42, 0.78, 0.48 }
-- A pill (since 2026-12-08, the user, with the welcome window's rounded
-- corners: the square switch looked flat and web-like): its ends round. Each
-- layer one whole texture, drawn at 2 times the switch's size, its edge 1.5
-- (Media/make_shape_art.py switch): made of half discs and a bar first, its
-- ends came out pixelated where they met; then at 4 times, shrunk that far its
-- edges still stepped a little. The art is 2:1, as the switch is
-- (32 x 16): a switch of another shape would stretch its ends. Made once a
-- switch, the square one's four textures; painting sets one color a layer.
local SWITCH_ART = (ns.HELP_DISC:gsub("HelpDisc$", "Themes\\Shapes\\Switch"))
local function SwitchLayer(button, layer, art)
	local t = button:CreateTexture(nil, layer)
	t:SetAllPoints()
	t:SetTexture(SWITCH_ART .. art)
	t.cineArt = art -- (which one: the welcome test checks it)
	-- (Off the pixel grid: on it, a curve this small comes out stepped.)
	if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false) end
	if t.SetTexelSnappingBias then t:SetTexelSnappingBias(0) end
	return t
end
function ns.MakeSwitchLook(button, w, h)
	w, h = w or 32, h or 16
	button:SetSize(w, h)
	button.edge = SwitchLayer(button, "BACKGROUND", "Pill")
	button.track = SwitchLayer(button, "BORDER", "Track")
	button.knob = SwitchLayer(button, "ARTWORK", "Knob") -- (round: a disc, tinted)
	button.knob:ClearAllPoints()
	-- (The knob's art keeps 1.5 of its 32 pixels clear on each side for its soft
	-- edge, 2026-12-08: the texture drawn that much bigger and that much further
	-- out, so the disc is h - 4 across, 2 in from the end, as before.)
	local disc = h - 4
	local size = disc * 32 / 29
	button.knob:SetSize(size, size)
	button.knobAt = 2 - (size - disc) / 2
	SwitchLayer(button, "HIGHLIGHT", "Track"):SetVertexColor(1, 1, 1, 0.1)
end
local function PaintLayer(t, r, g, b, a) t:SetVertexColor(r, g, b, a) end
function ns.PaintSwitchLook(button, on, dim)
	button.on = on and true or false
	button.knob:ClearAllPoints()
	if on then
		PaintLayer(button.edge, SWITCH_ON_EDGE[1], SWITCH_ON_EDGE[2], SWITCH_ON_EDGE[3], 1)
		PaintLayer(button.track, SWITCH_ON_TRACK[1], SWITCH_ON_TRACK[2], SWITCH_ON_TRACK[3], 1)
		button.knob:SetPoint("RIGHT", button, "RIGHT", -button.knobAt, 0)
		button.knob:SetVertexColor(0.92, 0.97, 0.92, 1)
	else
		PaintLayer(button.edge, 0.35, 0.35, 0.37, 1)
		PaintLayer(button.track, 0.07, 0.07, 0.08, 1)
		button.knob:SetPoint("LEFT", button, "LEFT", button.knobAt, 0)
		button.knob:SetVertexColor(0.5, 0.5, 0.52, 1)
	end
	button:SetAlpha(dim and 0.4 or 1)
end
end -- (do: the switch's locals kept in here, this file's main chunk at Lua's 200 local cap)

local function PaintHeaderSwitch(toggle)
	if not ns.GetDB() then return end
	local master = ns.PageSwitchOf(toggle.key)
	local held = master and ns.GetDB()[master] == false
	local on = not held and KeyGet(toggle.key) and true or false
	ns.PaintSwitchLook(toggle, on, held) -- (the CineMode page's switch, 2026-11-26)
	toggle:SetEnabled(not held)
end
-- A page's frames' Style page, by the page's id: a palette by its switch
-- (ns.StyleIcon): pages without tabs. Tabbed pages: after their tabs (ns.PageTabs);
-- the HUD's sections: SECTION_STYLES.
-- (Empty since 2026-12-11: every look a Style tab on its page, All Visions Style General's.)
local PAGE_STYLES = {}
-- The way back, a gear by the switch (ns.SettingsIcon), on a Style page without
-- tabs: the rest go back by theirs (ns.PageTabs). 2026-11-24. (Empty since
-- 2026-12-11: no gears left.)
local PAGE_BACKS = {}
ns.PAGE_BACKS = PAGE_BACKS -- (Tools/offline/stylebacklinks.lua)
local function MakeHeaderSwitch(content, switch)
	-- (switch.at: { parent, anchor }, a part of a page with its own switch, by
	-- its heading: the HUD's sections, 2026-11-17. switch.tip: its tooltip.)
	local at = switch.at
	if switch.header or not (switch.check and (at or content.pageHelp)) then return end
	local toggle = CreateFrame("Button", nil, at and at[1] or content.pageHelp:GetParent())
	toggle:SetPoint("LEFT", at and at[2] or content.pageHelpLast or content.pageHelp, "RIGHT", 8, 0)
	if not at then content.pageSwitch = toggle end -- (Favorites.lua's star goes past it)
	toggle:SetFrameLevel((at and at[1] or content.pageHelp):GetFrameLevel() + (at and 2 or 0))
	toggle.key, toggle.check = switch.key, switch.check
	ns.MakeSwitchLook(toggle) -- (the CineMode page's switch, 2026-11-26: it was a gold-edged one with On/Off in it)
	Tooltip(toggle, switch.tip or L["Turns this page on or off, same as right-clicking its icon."])
	toggle:SetScript("OnClick", function(self)
		local on = KeyGet(self.key) and true or false
		self.check:SetChecked(not on)
		self.check:GetScript("OnClick")(self.check, "LeftButton")
		if PlaySound and SOUNDKIT then
			PlaySound(on and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
		end
		PaintHeaderSwitch(self)
		if ns.PaintPageSwitches then ns.PaintPageSwitches() end
	end)
	toggle:SetScript("OnShow", PaintHeaderSwitch)
	-- (content.headerSwitchTwin: the key of a folder tab's own switch on this page, the Cameras
	-- page's General tab: the tab carries it, so this one stays hidden, 2026-12-16.)
	-- (2026-12-18, the user: "camera missing enable toggle", option A: shown, as the tab's own
	-- is too; no longer hidden. content.headerSwitchTwin is still set by CameraManager.lua.)
	if at then
		switch.header = toggle
		PaintHeaderSwitch(toggle)
		return
	end
	-- (A Style link right of the title: now right of the switch.)
	local link = content.titleLink
	if link and link.linkTitle == content.pageTitle then
		link:ClearAllPoints()
		link:SetPoint("LEFT", toggle, "RIGHT", 8, 0)
	else
		link = nil
	end
	-- (A palette past them to the page's Style page, 2026-11-17, or a gear
	-- back from a Style page, 2026-11-24: on the switch, hidden with it. By the
	-- page's name, which a page shown as it's made has only once it's
	-- registered: then on its next show. Till 2026-11-24 Visions General's
	-- palette was never made: Tools/offline/stylebacklinks.lua.)
	local function AddLinkIcon()
		-- (Up to the page's canvas: the switch's frame can be a holder in it.)
		local canvas = content
		while canvas and not canvas.pageName do canvas = canvas:GetParent() end
		local pageName = canvas and canvas.pageName
		if not pageName then return false end
		if content.tabbedPage then return true end -- (its tabs have its link: ns.PageTabs)
		-- (Shown as made only if its page is there, as this can be a frame after
		-- the page showed (its own OnShow check missed): release review
		-- 2026-11-24. A Vision's or an Atmosphere effect's look is made with
		-- Style left out too: ns.KeptLookPage, 2026-12-06.)
		local made, target
		if PAGE_STYLES[pageName] and (ns.ModuleLoaded("style") or ns.KeptLookPage(PAGE_STYLES[pageName])) then
			target = PAGE_STYLES[pageName]
			made = ns.StyleIcon(toggle, link or toggle, target, Tooltip)
		elseif PAGE_BACKS[pageName] and ns.SettingsIcon then
			target = PAGE_BACKS[pageName]
			made = ns.SettingsIcon(toggle, link or toggle, target, Tooltip)
		end
		if made and ns.PageMade and not ns.PageMade(target) then made:Hide() end
		if made then
			content.styleLinkIcons = content.styleLinkIcons or {}
			table.insert(content.styleLinkIcons, made)
		end
		return true
	end
	if not AddLinkIcon() then
		-- (Next frame too: it's registered by then, and on screen already.)
		local added = false
		local function Retry()
			if not added then added = AddLinkIcon() end
		end
		content:HookScript("OnShow", Retry)
		C_Timer.After(0, Retry)
	end
	switch.header = toggle
	content.pageHeaderSwitch = toggle -- (for pages in other files: shown or not as their part says)
	-- (content.headerSwitchOff: a part of the page with no switch of its own
	-- picked, a HUD section's banner icon: hidden till its HUD icon is.)
	toggle:SetShown(not content.headerSwitchOff)
	-- (content.areaChoice: an area's General page: its Off, CineMode or Always in the switch's place, UI/OverviewPage.lua.)
	if content.areaChoice then
		content.areaDrop = ns.AreaChoice(ns.lowHealthKit, toggle, content.areaChoice)
		content.areaDrop:SetShown(not content.headerSwitchOff)
	end
	if content.tabbedPage then ns.DropPageHeader(content) end -- (a page under tabs: none, StylePages.lua)
	PaintHeaderSwitch(toggle)
end
ns.PaintHeaderSwitches = function()
	for _, switch in pairs(pageSwitches) do
		if switch.header and switch.header:IsVisible() then PaintHeaderSwitch(switch.header) end
	end
end
local function RegisterPageSwitch(content, key, check)
	local switch = { key = key, check = check, frame = content }
	pageSwitches[content] = switch
	if check then
		check:Hide()
		check:SetHeight(1)
		check.searchLabel = nil
		check.hiddenSwitch = true -- (the stack under it starts close: Stack's Add)
		content:HookScript("OnShow", function() MakeHeaderSwitch(content, switch) end)
		if content:IsVisible() then MakeHeaderSwitch(content, switch) end
	end
end
-- A page shown under two icons, each with its switch (Health & Resources:
-- the Unit Frames icon's and the PRD's, 2026-11-17): its header switch and
-- its greying go by key (check: that switch's box) while that icon's is up.
-- (The same switch table changed, not a new one: controls keep theirs.)
function ns.SetPageSwitchKey(content, key, check)
	local switch = pageSwitches[content]
	if not switch or switch.key == key then return end
	switch.key, switch.check = key, check
	if switch.header then
		switch.header.key, switch.header.check = key, check
		PaintHeaderSwitch(switch.header)
	end
	Refresh()
end
-- A page of several sections (Unit Frames): its switch goes by the first that's on (sectionKeys, UI/ShowPages.lua). Asked
-- here as it's read or flipped from outside, a right-click on its icon, before the page was ever opened: it went by the
-- first, on or not. Checkup 2026-12-26.
ns.sectionKeys = {} -- (such a switch's box -> the key it goes by now)
function ns.PageSwitchNow(switch)
	local KeyNow = switch.check and ns.sectionKeys[switch.check]
	local key = KeyNow and KeyNow()
	if key and key ~= switch.key then
		switch.key = key
		if switch.header then switch.header.key = key end
	end
	return switch
end
-- A page whose tabs all edit one set of controls (Heal Vision's roles,
-- Vitals' parts): its controls greyed while the picked tab's switch (key,
-- nil: none) is off too, its own header switch as it is. 2026-11-17.
function ns.SetPageGate(content, key)
	local switch = pageSwitches[content]
	if not switch or switch.gate == key then return end
	switch.gate = key
	Refresh()
end
local function PageSwitch(content, key, label, tip, anchor, onChange)
	local check = Check(content, key, label, tip, function(value)
		ns.GetDB()[key] = value
		if onChange then onChange(value) end
		Refresh()
	end)
	check:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", -2, -14)
	RegisterPageSwitch(content, key, check)
	return check
end
-- A checkbox that acts as one choice in a group sharing a db key.
local function Choice(parent, key, value, label, tip)
	local cb = Check(parent, key, label, tip, function()
		KeyPut(key, value)
		Refresh()
	end)
	cb.Refresh = function(self) self:SetChecked(KeyGet(key) == value) end
	cb.sweepValue = value -- (/cine debug sweep: one of a set of picks, tried as one setting)
	return cb
end

-- A box of our own beside a dropdown, showing a font file (a font list's
-- hovered entry): its name and a line of letters in it, sized to them, just
-- right of the hovered line (line: the menu's; else the dropdown).
-- FontSample(nil) hides it; it hides itself too once the dropdown's menu closes.
local sample
local function FontSample(dropdown, file, name, line)
	if not dropdown then
		if sample then sample:Hide() end
		return
	end
	if not sample then
		sample = CreateFrame("Frame", nil, UIParent, BackdropTemplateMixin and "BackdropTemplate")
		sample:SetFrameStrata("TOOLTIP")
		if sample.SetBackdrop then
			sample:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8",
				edgeSize = 1 })
			sample:SetBackdropColor(0, 0, 0, 0.9)
			sample:SetBackdropBorderColor(1, 0.82, 0, 1)
		end
		sample.name = sample:CreateFontString(nil, "OVERLAY")
		sample.name:SetPoint("TOPLEFT", 10, -8)
		sample.name:SetWordWrap(false)
		sample.line = sample:CreateFontString(nil, "OVERLAY")
		sample.line:SetPoint("TOPLEFT", sample.name, "BOTTOMLEFT", 0, -6)
		sample.line:SetWordWrap(false)
		ns.SetOnUpdate(sample, function(self)
			if not (self.dropdown and self.dropdown.IsMenuOpen and self.dropdown:IsMenuOpen()) then self:Hide() end
		end)
	end
	-- (A file the game won't set yet, not loaded: the game's, until it is.)
	local fallback = (GameFontHighlight:GetFont())
	for text, size in pairs({ [sample.name] = 18, [sample.line] = 14 }) do
		local ok, set = pcall(text.SetFont, text, file, size, "")
		if not ok or set == false then text:SetFont(fallback, size, "") end
	end
	sample.name:SetText(name)
	sample.name:SetTextColor(1, 0.82, 0)
	sample.line:SetText("The quick brown fox 0123")
	sample.line:SetTextColor(1, 1, 1)
	sample:SetSize(math.max(sample.name:GetStringWidth(), sample.line:GetStringWidth()) + 20,
		sample.name:GetStringHeight() + sample.line:GetStringHeight() + 22)
	sample.dropdown = dropdown
	sample:ClearAllPoints()
	if line and line.GetRight then
		sample:SetPoint("LEFT", line, "RIGHT", 16, 0) -- (past the menu's edge)
	else
		sample:SetPoint("LEFT", dropdown, "RIGHT", 12, 0)
	end
	sample:Show()
end

-- A few choices side by side as one control ({ value, text, tip } each, each
-- width wide), the picked one gold with a line under it. key: a setting, or
-- { get, set }.
function ns.Segments(parent, key, choices, width, onChange)
	local holder = CreateFrame("Frame", nil, parent)
	holder:SetSize(#choices * (width + 1) - 1, 22)
	local buttons = {}
	for i, choice in ipairs(choices) do
		local button = CreateFrame("Button", nil, holder)
		button:SetSize(width, 22)
		button:SetPoint("LEFT", holder, "LEFT", (i - 1) * (width + 1), 0)
		button.back = button:CreateTexture(nil, "BACKGROUND")
		button.back:SetAllPoints()
		button.line = button:CreateTexture(nil, "ARTWORK")
		button.line:SetPoint("BOTTOMLEFT")
		button.line:SetPoint("BOTTOMRIGHT")
		button.line:SetHeight(2)
		button.line:SetColorTexture(1, 0.82, 0, 1)
		local glow = button:CreateTexture(nil, "HIGHLIGHT")
		glow:SetAllPoints()
		glow:SetColorTexture(1, 1, 1, 0.07)
		button.words = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		button.words:SetPoint("LEFT", 3, 1)
		button.words:SetPoint("RIGHT", -3, 1)
		button.words:SetWordWrap(false)
		button.words:SetText(choice.text)
		button.value = choice.value
		if choice.tip then Tooltip(button, choice.tip) end
		button:SetScript("OnClick", function()
			KeyPut(key, choice.value)
			if onChange then onChange(choice.value) end
			Refresh()
		end)
		buttons[i] = button
	end
	holder.buttons = buttons
	holder.Refresh = function()
		local now = ns.GetDB() and KeyGet(key)
		for _, button in ipairs(buttons) do
			local on = now == button.value
			button.back:SetColorTexture(on and 0.2 or 0.1, on and 0.17 or 0.1, on and 0.08 or 0.12, 0.95)
			button.line:SetShown(on)
			button.words:SetTextColor(on and 1 or 0.85, on and 0.82 or 0.85, on and 0 or 0.85)
		end
	end
	function holder.SetEnabled(_, on)
		for _, button in ipairs(buttons) do button:SetEnabled(on) end
		holder:SetAlpha(on and 1 or 0.4)
	end
	if type(key) == "string" then holder.settingKey = key end
	controls[#controls + 1] = holder
	RecordKey(parent, key)
	return holder
end

-- A dropdown for a db key with a fixed set of choices ({ value, text,
-- enabled = optional test(db): greyed in the menu unless it holds }), or
-- a function giving them each time the menu opens.
-- Returns nil on clients without the modern dropdown template.
local function Dropdown(parent, key, choices, width, onChange)
	local ok, dropdown = ns.MenuDropdown(parent)
	if not ok or not dropdown or not dropdown.SetupMenu then
		return nil
	end
	dropdown:SetWidth(width or 200)
	dropdown.searchSkip = true -- (it shows the current choice, not a label)
	dropdown:SetupMenu(function(_, rootDescription)
		-- (A long list scrolls: ns.MenuDropdown's.)
		local list = type(choices) == "function" and choices() or choices
		for _, choice in ipairs(list) do
			-- ({ title = text }: a heading row over the choices after it, not one
			-- to pick; ns.MenuTitle, safe in a fight.)
			if choice.title then ns.MenuTitle(rootDescription, choice.title) end
			local radio = not choice.title and rootDescription:CreateRadio(choice.text,
				-- SetupMenu builds the menu right away, before saved settings load.
				function()
					return ns.GetDB() ~= nil and KeyGet(key) == choice.value
				end,
				function()
					KeyPut(key, choice.value)
					if onChange then onChange(choice.value) end
					Refresh()
				end)
			-- (choice.texture: a strip of it at the entry's right, as the Style
			-- pages' texture lists show each; tinted choice.tint.)
			if choice.texture and radio and radio.AddInitializer then
				radio:AddInitializer(function(button)
					if not button.AttachTexture then return end
					local strip = button:AttachTexture()
					if choice.atlas then strip:SetAtlas(choice.texture) else strip:SetTexture(choice.texture) end
					strip:SetSize(90, 12)
					strip:SetPoint("RIGHT", button, "RIGHT", -6, 0)
					local tint = choice.tint or { 0.3, 0.75, 0.35 }
					strip:SetVertexColor(tint[1], tint[2], tint[3], 1)
					-- (Grey last, both ways: the menu's pooled textures came back
					-- in their own colors with only SetDesaturated, before the rest.)
					local grey = choice.atlas and true or false
					strip:SetDesaturated(grey)
					if strip.SetDesaturation then strip:SetDesaturation(grey and 1 or 0) end
				end)
			end
			-- (choice.font: hovered, a sample of it beside the dropdown. The menu's
			-- own lines can't take a font: the game won't let addons SetFont them.)
			if choice.font and radio and radio.SetOnEnter then
				radio:SetOnEnter(function(line) FontSample(dropdown, choice.font, choice.text, line) end)
				if radio.SetOnLeave then radio:SetOnLeave(function() FontSample(nil) end) end
			end
			-- (choice.tip: its tooltip in the open menu.)
			if choice.tip and radio and radio.SetTooltip then
				radio:SetTooltip(function(tooltip)
					tooltip:SetText(choice.text, 1, 1, 1)
					tooltip:AddLine(choice.tip, nil, nil, nil, true)
				end)
			end
			local db = ns.GetDB()
			if choice.enabled and db and radio and radio.SetEnabled then
				radio:SetEnabled(choice.enabled(db) and true or false)
			end
		end
	end)
	dropdown.Refresh = function(self) self:GenerateMenu() end
	-- (/cine debug sweep, Dev/Sweep.lua: its choices, its setting now, and a
	-- pick as clicking a choice in its menu does.)
	dropdown.sweepChoices = choices
	dropdown.sweepGet = function() return KeyGet(key) end
	dropdown.sweepPick = function(value)
		KeyPut(key, value)
		if onChange then onChange(value) end
		Refresh()
	end
	controls[#controls + 1] = dropdown
	RecordKey(parent, key)
	Remember(dropdown, key, function(where, changed)
		return Dropdown(where, key, choices, width, function(value)
			if onChange then onChange(value) end
			changed(value)
		end)
	end)
	return dropdown
end

-- A setting's control made again on parent, as its own page has it (its
-- tip, its greying): changed(value) after each change. Nil for a setting
-- with no control remembered.
-- (The pages whose controls the Scripts page's steps show, once they wait
-- for their first open, lazyPages: Camera Settings, Effects (Haze strength).
-- Each made, in turn, until the key's control is there; once each.)
-- (On ns, not a local: this file's main chunk is at the 200 locals cap.)
ns.lazyControlSources = {}
function ns.SettingControl(key, parent, changed)
	local made = settingMakers[key]
	for i = 1, #ns.lazyControlSources do
		if made then break end
		ns.lazyControlSources[i]("a setting's control on the Scripts page")
		made = settingMakers[key]
	end
	if not made then return nil end
	local control = made.make(parent, changed)
	if not control then return nil end
	if made.control.searchTip then Tooltip(control, made.control.searchTip) end
	if made.control.greyTest then GreyUnless(control, made.control.greyTest) end
	control.settingType = made.control.GetObjectType and made.control:GetObjectType() or nil
	control.settingName = made.control.inlineName -- (a dropdown's name, drawn beside it on its own page)
	return control
end

local SCROLLBAR_WIDTH = 26

-- Puts a page's settings back to their defaults: each setting its controls
-- show (a list kept as a table, like the Standard Frames columns, is emptied,
-- which means its defaults).
-- Lists whose defaults are in code and that are nil until changed (emptied,
-- they'd be an empty list rather than the defaults).
local RESET_TO_NIL = { hoverGroups = true }

-- The unit frames' parts and their names, in the order the pages list them.
function ns.UnitPartLabels()
	return {
		{ "Portrait", L["Portrait"] }, { "Name", L["Name"] }, { "NameBack", L["Name background"] },
		{ "Level", L["Level"] }, { "LevelBack", L["Level background"] },
		{ "Health", L["Health bar"] }, { "DeadText", L["Dead text"] }, { "Power", L["Power bar"] }, { "Numbers", L["Bar numbers"] },
		{ "Art", L["Frame art"] },
		{ "PvP", L["PvP icon"] }, { "Icons", L["Icons"] }, { "Auras", L["Auras"] },
		{ "CombatText", L["Hit text"] }, { "Threat", L["Threat"] },
		-- (Third: its label's tooltip.)
		{ "ThreatPercent", L["Threat percent"], L["How much of the mob's threat you have, as a number over the frame. The game shows none while you fight a mob alone. Turns on the game's own setting for it, which shows it on boss frames too."] },
		{ "CastBar", L["Cast bar"] },
	}
end
-- Lists holding what you made beside settings: a page's Reset leaves those
-- entries as they are, as Reset Settings does (Profiles.lua's
-- RESET_PROFILE_KEEPS). [key] = fn(entry): true for one of yours.
local CAMERA_ROWS_MINE = { order = true, custom = true, extras = true, sort = true }
local CAMERA_ROW_FIELDS_MINE = { name = true, triggers = true } -- (your names and added triggers, on any row)
local RESET_KEEPS_MINE = {
	-- (The Nameplates rows' names you gave them.)
	markNames = function() return true end,
	-- (Your own triggers and the copies of rows you added: all of theirs. The
	-- rows' order, as it says which copies there are. A built-in trigger's own
	-- row goes back: its ticks, When, and Add back for one you deleted.)
	cameraRows = function(entry)
		if CAMERA_ROWS_MINE[entry] then return true end
		local id, field = tostring(entry):match("^([^.]+)%.(.+)$")
		if not id then return false end
		return CAMERA_ROW_FIELDS_MINE[field] or ns.CameraRowMine(id)
	end,
}
-- More for a page's reset to do: [page content] = fn, after its settings are back.
local resetHooks = {}
local function DeepCopy(source)
	if type(source) ~= "table" then return source end
	local result = {}
	for k, v in pairs(source) do result[k] = DeepCopy(v) end
	return result
end
-- only: just these settings of the page (a part's own Reset), key -> true.
local function ResetPage(content, only)
	if ns.CloseRuleEditor then ns.CloseRuleEditor() end -- (closed after, its rule came back over the reset)
	local db = ns.GetDB()
	-- (A page showing another's settings too, the main page's General tab:
	-- those reset with it.)
	if content and content.alsoResets and not only then ResetPage(content.alsoResets) end
	-- (The active profile's values, not just the defaults; its reset point's
	-- if the player saved one.)
	local base = ns.ResetBase()
	local point = db.profileResetPoints and db.profileResetPoints[ns.ActiveProfile()]
	local oldHoverGroups = db.hoverGroups -- (a reset puts a list back: groups gone lose their keys, below)
	-- (A row of a shared list that's yours, as RESET_KEEPS_MINE: your own
	-- triggers' and added copies' When went, the rows themselves left on the
	-- page with nowhere to play. Checkup 2026-12-12.)
	local function Yours(row)
		local id = type(row) == "string" and row:match("^trig:(.+)$")
		return id and ns.CameraRowMine(id)
	end
	-- (A page's on/off switches stay as they are, its tabs' and its hub's
	-- master too: a reset is for its settings. The user's call, 2026-11-21.)
	local switches = {}
	for _, switch in pairs(pageSwitches) do
		if switch.key then switches[switch.key] = true end
	end
	for key in pairs(ns.resetKeepsSwitches or {}) do switches[key] = true end
	for key in pairs(pageKeys[content] or {}) do
		local default = base[key]
		local rows = pageRows[content] and pageRows[content][key]
		local mine = RESET_KEEPS_MINE[key]
		if (only and not only[key]) or switches[key] then -- luacheck: ignore 542 (not this part's, or a switch)
		elseif mine and type(db[key]) == "table" then
			-- Back to the profile's own entries, but for yours.
			local from = type(default) == "table" and default or {}
			for k in pairs(db[key]) do
				if not mine(k) and from[k] == nil then db[key][k] = nil end
			end
			for k, v in pairs(from) do
				if not mine(k) then db[key][k] = DeepCopy(v) end
			end
		elseif RESET_TO_NIL[key] and not (point and point[key]) then
			db[key] = nil
		elseif type(default) == "table" then
			-- A built-in profile's own list or the reset point's (copied: those
			-- stay as they are), just this page's rows of it when pages share it.
			if rows and type(db[key]) == "table" then
				for k in pairs(rows) do
					if not Yours(k) then db[key][k] = DeepCopy(default[k]) end
				end
			else
				db[key] = DeepCopy(default)
			end
		elseif type(db[key]) == "table" and default == nil then
			for k in pairs(db[key]) do
				-- (false: a row above the page's first heading, its own still.)
				if (not rows or rows[k] ~= nil) and not Yours(k) then
					db[key][k] = nil
				end
			end
		else
			db[key] = default
		end
	end
	if oldHoverGroups and db.hoverGroups ~= oldHoverGroups and ns.ForgetLostHoverKeys then ns.ForgetLostHoverKeys(oldHoverGroups) end
	ns.letterboxDirty = true
	if ns.ResyncVitalsLook then ns.ResyncVitalsLook(true) end -- (the theme's own look back on its settings)
	if resetHooks[content] then resetHooks[content]() end
	if ns.InvalidateSceneGroups then ns.InvalidateSceneGroups() end -- (the Scenes page's rows, changed in place)
	if ns.RefreshTint then ns.RefreshTint() end
	if ns.ApplyUnitFrameParts then ns.ApplyUnitFrameParts() end
	if ns.RefreshActionBarStyle then ns.RefreshActionBarStyle() end
	if ns.RefreshMinimapStyle then ns.RefreshMinimapStyle() end
	if ns.RefreshQuestTrackerStyle then ns.RefreshQuestTrackerStyle() end
	if ns.RefreshInterfaceRecolor then ns.RefreshInterfaceRecolor() end
	if ns.ApplyGraphicsPlus then ns.ApplyGraphicsPlus() end
	if ns.CheckHeadSwayReload then ns.CheckHeadSwayReload() end -- (its line and our Reload box: ShoulderCam.lua)
	-- (A Style Interface page back at the game's look: its switch off, as it
	-- starts. StylePages.lua's ns.SettleStyleToGame, 2026-12-10.)
	local own = pageSwitches[content]
	if own and own.key and ns.SettleStyleToGame then ns.SettleStyleToGame("page reset", { [own.key] = true }) end
	Refresh()
end

StaticPopupDialogs.CINEMATIC_RESET_PAGE = {
	text = L["Put this page's settings back to your profile's defaults?"],
	button1 = YES, button2 = NO,
	OnAccept = function(_, content) ResetPage(content) end,
	timeout = 0, whileDead = true, hideOnEscape = true,
}
-- A part of a page's own Reset: data = { content, keys = key -> true, after = fn }.
StaticPopupDialogs.CINEMATIC_RESET_PART = {
	text = L["Put these settings back to your profile's defaults?"],
	button1 = YES, button2 = NO,
	OnAccept = function(_, data)
		ResetPage(data.content, data.keys)
		if data.after then data.after() end
	end,
	timeout = 0, whileDead = true, hideOnEscape = true,
}

-- noReset: no "Reset page" button (the main page has its own reset for everything).
local function CreateScrollPage(noReset)
	local canvas = CreateFrame("Frame")
	local scroll = ns.SkinScroll(CreateFrame("ScrollFrame", nil, canvas, "UIPanelScrollFrameTemplate"))
	scroll:SetPoint("TOPLEFT", 0, -4)
	scroll:SetPoint("BOTTOMRIGHT", -SCROLLBAR_WIDTH, 4)
	local content = CreateFrame("Frame", nil, scroll)
	content:SetSize(600, 1)
	scroll:SetScrollChild(content)
	canvas.scroll, canvas.content = scroll, content
	scroll:SetScript("OnSizeChanged", function(_, width)
		content:SetWidth(width)
	end)
	-- A picture that stays put at the page's top while the rest scrolls under it (UI/CardKit.lua): the
	-- scroll starts below it, and the wheel over it scrolls the page.
	function canvas.PinTop(frame, height, x)
		frame:SetParent(canvas)
		frame:ClearAllPoints()
		frame:SetPoint("TOPLEFT", canvas, "TOPLEFT", x or 0, -10)
		scroll:SetPoint("TOPLEFT", 0, -(height + 18))
		frame:EnableMouseWheel(true)
		frame:SetScript("OnMouseWheel", function(_, delta) scroll:GetScript("OnMouseWheel")(scroll, delta) end)
	end
	-- The mouse wheel glides the page (2026-11-17), WHEEL_STEP a notch (the
	-- game's own, half the view, took a short page top to bottom in one notch,
	-- 2026-11-17); notches in a row add up. Moved by anything else meanwhile
	-- (its bar dragged, a page opened at its top): stopped.
	local WHEEL_STEP = 60
	do
		local glide = CreateFrame("Frame", nil, scroll)
		local goal, last
		local function Stop()
			goal = nil
			ns.SetOnUpdate(glide, nil)
		end
		local function Step(_, elapsed)
			local now = scroll:GetVerticalScroll()
			if not goal or math.abs(now - last) > 0.5 then return Stop() end
			local nextY = now + (goal - now) * math.min(1, elapsed * 14)
			if math.abs(goal - nextY) < 0.5 then nextY = goal end
			scroll:SetVerticalScroll(nextY)
			last = nextY
			if nextY == goal then Stop() end
		end
		scroll:SetScript("OnMouseWheel", function(self, delta)
			local now = self:GetVerticalScroll()
			local from = (goal and math.abs(now - last) <= 0.5) and goal or now
			-- (A page's range can come back secret, something on it placed by a
			-- hidden number: ns.ScrollRange.)
			local range = ns.ScrollRange(self)
			if not range then return end
			goal = math.max(0, math.min(range, from - delta * WHEEL_STEP))
			last = now
			ns.SetOnUpdate(glide, Step)
		end)
	end
	-- Every page gets a "Reset page" button, top right; it scrolls away with
	-- the top of the page (left in place, the settings scrolled under it), and
	-- goes on a page with no settings of its own.
	local reset = ns.PanelButton(content)
	reset:SetSize(100, 22)
	reset:SetPoint("TOPRIGHT", content, "TOPRIGHT", -8, -8)
	reset:SetText(L["Reset page"])
	reset.searchSkip = true
	Tooltip(reset, L["Puts this page's settings back to your profile's values."])
	reset:SetScript("OnClick", function()
		ns.ShowPopup("CINEMATIC_RESET_PAGE", nil, nil, content)
	end)
	reset:SetScript("OnShow", function(self)
		if noReset or not pageKeys[content] then
			self:Hide()
		end
	end)
	canvas.resetButton = reset
	canvas.noReset = noReset -- (the page menu's Reset page: menu.MakePageBar)
	return canvas, content
end

-- How far below its top a frame's widgets reach (nil before it's laid out).
local function ContentDepth(content)
	local top = content:GetTop()
	if not top then
		return nil
	end
	local lowest = top
	-- (depthSkip: a frame that hangs from the page's bottom itself (Nameplate Style's framed
	-- panel): counted, the page could never get shorter again, the user 2026-11-25 "lot of
	-- empty space" under a short part after a tall one.)
	local function consider(object)
		if object:IsShown() and not object.depthSkip then
			local bottom = object:GetBottom()
			if bottom and bottom < lowest then
				lowest = bottom
			end
		end
	end
	for _, child in ipairs({ content:GetChildren() }) do
		consider(child)
		if child:IsShown() and not child.depthSkip then
			for _, grandchild in ipairs({ child:GetChildren() }) do consider(grandchild) end
			for _, region in ipairs({ child:GetRegions() }) do consider(region) end
		end
	end
	for _, region in ipairs({ content:GetRegions() }) do consider(region) end
	return top - lowest
end

-- Size the scrolling content to reach just past its lowest widget, so the
-- scroll range always fits however many settings a page has.
local function FitContentHeight(content)
	-- (The folder tabs' boxes (ns.PageTabsBelow) sized to their tab first, so the page's
	-- height counts them. One field read when a page has none.)
	local fits = content.boxFits
	if fits then
		for i = 1, #fits do fits[i]() end
	end
	local depth = ContentDepth(content)
	if depth then
		content:SetHeight(depth + (content.fitTail or 16)) -- (fitTail: 0 on a page filled to its bottom)
	end
end

-- The options window a page's frame is in: the frame under UIParent it's in
-- (the Cooldown page's docking, Range Vision's popup).
function ns.OptionsWindowOf(frame)
	while frame and frame.GetParent and frame:GetParent() and frame:GetParent() ~= UIParent do
		frame = frame:GetParent()
	end
	return frame
end

-- OnShow for a page: refresh, then fit the scroll height (again next frame,
-- once text and anchors have settled).
local function PageShown(refresh, content)
	return function()
		-- (/cine debug pages: a page opened from the list, not its icon, timed on its own)
		local own = not ns.pageRun and CinematicDB and CinematicDB.pageTimesOn
			and ns.StartPageRun(((PageOf(content) or {}).pageName or "?") .. " (from the list)")
		local started = debugprofilestop()
		ns.ApplyMenuSkin() -- (the Menu look, as it is now: Forever's Character Models may have changed)
		local looked = debugprofilestop()
		ns.pageTiming = nil
		refresh()
		local refreshed = debugprofilestop()
		FitContentHeight(content)
		local fitted = debugprofilestop()
		-- (Dev copy: a line in chat when a page is slow to open, to find why.
		-- Off for now; set ns.pageTimingLog = true to bring it back.)
		if ns.isDev and ns.pageTimingLog and fitted - started > 30 then
			local timing, slow = ns.pageTiming, {}
			for _, each in ipairs(timing and timing.slowest or {}) do
				slow[#slow + 1] = ("%s %.0f"):format(each[2], each[1])
			end
			ns.Print(("page open %.0f ms: look %.0f, refresh %.0f (%s controls; slowest: %s), fit %.0f"):format(
				fitted - started, looked - started, refreshed - looked, timing and timing.count or "?",
				#slow > 0 and table.concat(slow, ", ") or "-", fitted - refreshed))
		end
		local run = ns.pageRun
		if run then
			local timing = ns.pageTiming
			run.look, run.refresh, run.fit = looked - started, refreshed - looked, fitted - refreshed
			run.controls = timing and ("%d of %d"):format(timing.refreshed or 0, timing.count or 0)
			local slow = {}
			for _, each in ipairs(timing and timing.slowest or {}) do
				slow[#slow + 1] = ("%s %.1f"):format(each[2], each[1])
			end
			run.slowest = table.concat(slow, ", ")
		end
		if own then
			own.show = fitted - started
			ns.EndPageRun(own)
		end
		C_Timer.After(0, function()
			local fitStart = run and debugprofilestop()
			FitContentHeight(content)
			if run then run.laterFit = (run.laterFit or 0) + debugprofilestop() - fitStart end
		end)
	end
end

-- (/cine debug pages: each page switch timed into CinematicDB.pageTimes, the
-- last 30, for finding why switching pages lags. Its steps' ms, then the whole
-- frame's: from the click to the next frame, the game's layout and drawing too.)
function ns.StartPageRun(name)
	if not (CinematicDB and CinematicDB.pageTimesOn) then
		ns.pageRun = nil
		return
	end
	ns.pageVisits = ns.pageVisits or {}
	ns.pageVisits[name] = (ns.pageVisits[name] or 0) + 1
	local run = { name = name, started = debugprofilestop(), fps = GetFramerate(), visit = ns.pageVisits[name] }
	ns.pageRun = run
	return run
end
-- (ns.pageRunWatch: the first OnUpdate after a switch: when the game's own drawing of it is done)
function ns.EndPageRun(run)
	if not run or ns.pageRun ~= run then return end
	run.lua = debugprofilestop() - run.started
	ns.pageRun = nil
	ns.pageRunWatch = ns.pageRunWatch or CreateFrame("Frame")
	ns.pageRunWatch:SetScript("OnUpdate", function(self)
		self:SetScript("OnUpdate", nil)
		run.update = debugprofilestop() - run.started
	end)
	C_Timer.After(0, function()
		local frame = debugprofilestop() - run.started
		local list = CinematicDB.pageTimes or {}
		CinematicDB.pageTimes = list
		table.insert(list, 1, ("%s (visit %d): lua %.1f ms (select %.1f, show %.1f [look %.1f, refresh %.1f, fit %.1f], "
			.. "switches %.1f), first OnUpdate at %.1f, later fit %.1f, to next frame %.1f ms (a frame is %.1f); "
			.. "controls %s; slowest: %s"):format(
			tostring(run.name), run.visit, run.lua, run.select or 0, run.show or 0, run.look or 0, run.refresh or 0,
			run.fit or 0, run.switches or 0, run.update or -1, run.laterFit or -1, frame,
			1000 / math.max(run.fps, 1), run.controls or "-",
			run.slowest ~= "" and run.slowest or "-"))
		list[61] = nil -- (60 kept: a whole settings tour)
	end)
end

-- The pages' sections that open and close with a click remember it across
-- reloads (ns.db.sectionsOpen: section.id -> true or false); one never
-- clicked opens as its page says. Pages are built before the settings load,
-- so Restore takes what was saved at the first layout after they have.
local SectionState = {}
-- What was saved for id, or default.
function SectionState.Saved(id, default)
	local saved = ns.db and ns.db.sectionsOpen and ns.db.sectionsOpen[id]
	if saved == nil then
		return default
	end
	return saved
end
-- section: { id, open }. (open nil: back to what its page says.)
function SectionState.Save(section, open)
	section.open = open
	if ns.db and ns.db.sectionsOpen then
		ns.db.sectionsOpen[section.id] = open
	end
end
function SectionState.Restore(section)
	if not section.restored and ns.db and ns.db.sectionsOpen then
		section.restored = true
		section.open = SectionState.Saved(section.id, section.open)
	end
	return section.open
end

-- Search (on the main page): finds a setting on any page by its label,
-- tooltip or note, and opens its page with it highlighted. (The game's own
-- search box can't see inside pages drawn like these.)
local searchPages = {} -- { name = page name (nil: the main page), canvas = its canvas }, as listed
-- Every settings page as listed (PageShots.lua walks them): read only.
function ns.SettingsPages() return searchPages end
-- Our settings pages on the screen now, kept as they show and hide (a hidden
-- settings window hides them too), for ns.OurSettingsShown: asking every
-- page each time cost 0.1 ms a call, a profile showed, 2026-11-11.
ns.shownSettingsCanvases = {}
-- (No backing of our own under the pages: a solid one, 2026-12-06, was taken
-- out 2026-12-10, the user: "i dont think i like it". Our pages sit on the
-- game's own 80% window, as its pages do; what's behind shows through there
-- too.)
do -- (a block: this file's main chunk is near Lua's 200 locals)
local function ClosedLater() -- (one function, no closure per close)
	if not next(ns.shownSettingsCanvases) then ns.SettingsClosedAsk() end
end
function ns.WatchSettingsCanvas(canvas)
	local shown = ns.shownSettingsCanvases
	canvas:HookScript("OnShow", function(self) shown[self] = true end)
	canvas:HookScript("OnHide", function(self)
		shown[self] = nil
		-- (Closed: every ns.SettingsGate asks again, Core.lua. One asked only
		-- while it was shut would keep its answer from before.)
		if not next(shown) and ns.BumpSettings then ns.BumpSettings() end
		-- (Still none a frame on: closed, or another addon's page, not one of
		-- ours swapped for another. Then the Reload box for a change that
		-- waits for it: Modules.lua's ns.SettingsClosedAsk, Head sway's.)
		if not next(shown) and ns.SettingsClosedAsk then C_Timer.After(0, ClosedLater) end
	end)
	-- (Not one with no parent yet: not in the settings window, and left
	-- shown it would count as open till first shown and hidden there.)
	if canvas:GetParent() and canvas:IsVisible() then
		shown[canvas] = true
	end
end
end

-- Text as shown, without colour codes; nil if it has no words.
local function SearchText(text)
	if type(text) ~= "string" then return nil end
	text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|n", " ")
	if not text:find("%a") then return nil end
	return text
end

-- Every page's settings, headings and notes as they are now (pages show and
-- hide rows as settings change). rank: 0 a page, 1 a label or heading, 3 a note.
-- pages: just those pages' (a sub-page's or hub's own search box).
-- Also the controls by their setting's key (frame.settingKey, set by
-- Remember): keyed[key] = the first such entry found.
ns.searchPrepare = {} -- pages that fill their rows only when shown: called to fill them before a search
-- Pages whose body is made the first time they're needed, not at login: the
-- two that cost the most to make (HUD ~300 ms and Hover Groups ~190 ms of the
-- ~1.35 s every page took on Forever, 2026-11-16). Opening the page makes it,
-- and so does anything that reads every page: the search (and /cine find),
-- ns.PageSettings (the profiles), ns.SettingIds. The log says when each is made.
local lazyPages = { list = {}, waiting = {} }
ns.lazySettingsPages = lazyPages.waiting -- (each { name, made, Make }: /cine debug pagecost)
-- Made ahead a few ms a frame, not in one go (2026-11-18: the HUD took 351 ms
-- in one frame, Hover Groups 215, Nameplates 139, a profile showed): the build
-- runs in a coroutine, stopping at ns.PageBuildStep (at the start of the
-- widget makers) once BUDGET ms are spent, resumed the next frame. Opened,
-- searched or read meanwhile: finished there and then. (Waits out fights.)
lazyPages.BUDGET = 3
-- While a search waits on them, the settings open: 12 ms a frame and as many
-- pages as fit (ns.MakeLazyPagesSoon's rush). At 3 ms, one page a frame, the
-- 96 a search needed took 9 s of "Searching..." for 3.1 s of work (560
-- frames, the user's log, 2026-12-11).
lazyPages.RUSH = 12
-- Time and garbage between a build's steps, for the profiler: a timed call
-- around a stop would count the frames between as its own (Profiler.lua).
lazyPages.pause = { ms = 0, kb = 0 }
ns.pageBuildPause = lazyPages.pause
-- (now: stop whatever was spent, for a heavy part next: a builder's own body.)
function ns.PageBuildStep(now)
	local job = lazyPages.job
	if not job or job.finishing then return end
	local running = coroutine.running()
	if running ~= job.co and (not running or running ~= job.inner) then return end
	local spent = debugprofilestop() - job.resumed
	-- (frameBudget: what's left of a rush's frame, MakeLazyPagesSoon.)
	if spent < (now and 0.5 or lazyPages.frameBudget or lazyPages.BUDGET) then return end
	-- (Only with no C between here and the build: in Lua 5.1 a yield across a
	-- pcall, an OnShow or a sort errors. Such a spot: the next few skip the look.)
	if job.skipLooks > 0 and not now then
		job.skipLooks = job.skipLooks - 1
		return
	end
	-- (ns.Stack: "" when the game won't say, a secret stack: Checks.lua. Then
	-- it can't be shown there's no C in between: no stop. Release review 2026-11-29.)
	local stack = (debugstack and ns.Stack(3, 100, 100))
		or (debug and debug.traceback and debug.traceback()) or "[C]"
	if stack == "" or stack:find("[C]", 1, true) then
		job.skipLooks = 3
		job.blocked = job.blocked + 1
		job.blockedAt = job.blockedAt or lazyPages.Where(stack)
		return
	end
	job.stopAt = lazyPages.Where(stack)
	coroutine.yield()
end
-- A named spot in a page's build, for its made line: the slowest stretch
-- between two spots (or a resume and a spot) without a stop between. Not in
-- a build: returns at once. (Spots in the Style editor, 2026-12-11: its 90-120
-- ms frame lay between its tool bar and first row, which part unknown.)
function ns.PageBuildMark(label)
	local job = lazyPages.job
	if not job then return end
	local running = coroutine.running()
	if running ~= job.co and (not running or running ~= job.inner) then return end
	local now = debugprofilestop()
	if job.markAt then
		local gap = now - job.markAt
		if gap > (job.markGap or 0) then job.markGap, job.markFrom, job.markTo = gap, job.markLabel, label end
	end
	job.markAt, job.markLabel = now, label
end
-- ns.Guard(fn, ...), but a page build may still stop inside fn: a pcall in
-- between is C, so a stop there was always skipped (the Style editor's first
-- draw, ns.StyleEditorPage: 108-151 ms in one frame, 2026-12-11). In a build:
-- fn in a coroutine of its own (its errors caught by resume, as Guard's), the
-- build stopping each time it does. Not in one: ns.Guard. (One coroutine per
-- call in a build, ~1 KB; outside, nothing more than Guard.)
function ns.GuardBuild(fn, ...)
	local job = lazyPages.job
	if not fn then return end
	if not job or job.finishing or job.inner or coroutine.running() ~= job.co then return ns.Guard(fn, ...) end
	-- (Its own yield below crosses what's between here and the build: no C
	-- there (a pcall, an OnShow), as PageBuildStep's look; else Guard's way.)
	local stack = (debugstack and ns.Stack(2, 100, 100))
		or (debug and debug.traceback and debug.traceback()) or "[C]"
	if stack == "" or stack:find("[C]", 1, true) then return ns.Guard(fn, ...) end
	local co = coroutine.create(fn)
	job.inner = co
	local ok, err = coroutine.resume(co, ...)
	while ok and coroutine.status(co) ~= "dead" do
		job.innerStops = (job.innerStops or 0) + 1 -- (the log's made line, lazysearch.lua)
		coroutine.yield() -- (the build's own stop: the next frame, or at once if finishing)
		ok, err = coroutine.resume(co)
	end
	job.inner = nil
	if not ok then
		local okStack, stack = pcall(debugstack, co, 0, 30, 30)
		pcall(ns.ReportError, err, okStack and stack or nil, true)
	end
end
-- Where a build stopped, for the log: its first few file:line spots, the
-- innermost first (the profiler's own wrappers left out).
function lazyPages.Where(stack)
	local spots = {}
	for file, line in stack:gmatch("([%w_]+%.lua)%]?:(%d+)") do
		if file ~= "Profiler.lua" and file ~= "Diagnostics.lua" then
			spots[#spots + 1] = file .. ":" .. line
			if #spots == 3 then break end
		end
	end
	return #spots > 0 and table.concat(spots, " < ") or "?"
end
-- Builds a page off the gamepad UI's watch. With Forever's gamepad UI and the
-- settings open, the game's SmartNavigation looks over every button in the
-- whole settings window each time a frame is made inside it (its CreateFrame
-- hook: SmartNavigation.lua UpdateParent > RefreshButtonGroups): thousands of
-- looks for a page's thousands of frames. The HUD page took 19 s, till the
-- game stopped it half made ("script ran too long", a player's log,
-- 2026-11-26). Made with the canvas off the window (no parent, at the same
-- scale and level), the hook finds no window; put back, one new frame on it
-- has the game look over the window once.
function lazyPages.OffNav(canvas, fn, ...)
	local nav = rawget(_G, "SmartNavigation")
	local panels = type(nav) == "table" and rawget(nav, "activePanels")
	local parent = canvas and canvas.GetParent and canvas:GetParent()
	if not (type(panels) == "table" and #panels > 0 and parent) then return fn(...) end
	local scale, level = canvas:GetScale(), canvas:GetFrameLevel()
	local effective = canvas:GetEffectiveScale()
	canvas:SetParent(nil)
	canvas:SetScale(effective)
	lazyPages.offNav = (lazyPages.offNav or 0) + 1 -- (/cine debug gamepadpages)
	local results = { pcall(fn, ...) }
	canvas:SetParent(parent)
	canvas:SetScale(scale)
	canvas:SetFrameLevel(level)
	CreateFrame("Frame", nil, canvas) -- (the game's one look over the window)
	if not results[1] then error(results[2], 0) end
	return unpack(results, 2)
end
ns.BuildOffNav = lazyPages.OffNav
-- Runs the job a step (or to its end, finishing); true once made.
function lazyPages.Run(job, finishing)
	if finishing then job.finishing = true end
	local pause = lazyPages.pause
	repeat
		if job.pausedAt then
			pause.ms = pause.ms + (debugprofilestop() - job.pausedAt)
			pause.kb = pause.kb + math.max(0, collectgarbage("count") - job.pausedKb)
			job.pausedAt = nil
		end
		local from = job.stopAt or "the start"
		job.resumed = debugprofilestop()
		job.markAt, job.markLabel = job.resumed, "resumed" -- (ns.PageBuildMark: no stretch across frames)
		local ok, err = lazyPages.OffNav(job.canvas, coroutine.resume, job.co)
		local spent = debugprofilestop() - job.resumed
		job.work, job.steps = job.work + spent, job.steps + 1
		if spent > job.longest then
			job.longest, job.longestFrom = spent, from
			job.longestTo = coroutine.status(job.co) == "dead" and "the end" or job.stopAt
		end
		if not ok then
			job.failed = true
			local okStack, stack = pcall(debugstack, job.co, 0, 30, 30)
			pcall(ns.ReportError, err, okStack and stack or nil, true)
		end
		if coroutine.status(job.co) == "dead" then
			if lazyPages.job == job then lazyPages.job = nil end
			ns.SetOnUpdate(lazyPages.stepper, nil)
			if job.onEnd then job.onEnd(not job.failed) end
			if ns.Log then
				ns.Log("load", ("settings page %s made when first needed (%s) in %d ms over %d frames%s,"
					.. " longest %.1f ms (from %s to %s)%s")
					:format(job.name, job.why or "?", job.work, job.steps,
						job.finishing and ", finished at once" or "", job.longest,
						tostring(job.longestFrom), tostring(job.longestTo),
						job.blocked > 0 and (", %d stops skipped (C in the way, first at %s)")
							:format(job.blocked, tostring(job.blockedAt)) or "")
					.. (job.innerStops and (", %d stops in guarded draws"):format(job.innerStops) or "")
					.. (job.markGap and (", slowest marked stretch %.1f ms (%s to %s)"):format(job.markGap,
						tostring(job.markFrom), tostring(job.markTo)) or "")
					.. (lazyPages.rushing and ", rushed" or ""))
			end
			return true
		end
		job.pausedAt, job.pausedKb = debugprofilestop(), collectgarbage("count")
	until not job.finishing
	return false
end
function lazyPages.Start(name, build, why, canvas)
	local job = { name = name, why = why, co = coroutine.create(build), work = 0, steps = 0, longest = 0,
		skipLooks = 0, blocked = 0, canvas = canvas }
	lazyPages.job = job
	lazyPages.stepper = lazyPages.stepper or CreateFrame("Frame")
	-- (Its own section in a profile: the timed calls stopped inside it stay
	-- under it, Profiler.lua.)
	-- (Waits while /cine debug loops measures: its own time, 0.25 ms a frame
	-- over the 20 seconds, swamped the loops it was measuring, 2026-11-20.)
	-- (A rush runs it from its own frame, MakeLazyPagesSoon: not twice a frame.)
	local function Step()
		if InCombatLockdown() or ns.loopAudit or lazyPages.rushing then return end
		lazyPages.Run(job)
	end
	ns.SetOnUpdate(lazyPages.stepper, ns.Profiled and ns.Profiled("Settings page made ahead", Step) or Step)
	return job
end
-- A build that stopped partway (an error, or the game's "script ran too long"):
-- the page stayed half made for good, its outward calls (ns.PickFramesIcon...)
-- reading locals it never got to (panel nil at Options.lua:9401, 2026-11-29,
-- a GamepadXIV player). Now what it made is put back: the ns functions it set
-- or changed back as they were, the frames it added hidden, and a line on the
-- page says to /reload. It isn't made again in that session: its settings,
-- search rows and hooks are already half registered.
-- (Cost, once per page build: at its start ns (~3,900 keys) walked twice and
-- its canvas once (a few frames before its body is made); at its end nothing
-- more, unless it stopped partway or another build is open. The copies of ns
-- are kept and filled again (lazyPages.spare), not made new per page: no
-- garbage after the first. A build made while another is open (a page opened
-- while one is made ahead) hands its own changes to that one at its end, so
-- that one's put back can't undo them.)
lazyPages.open, lazyPages.spare, lazyPages.canvases = {}, {}, {}
-- (Only functions are put back: a value a build changed stays.)
local function Changed(old, new)
	return old ~= new and (type(old) == "function" or type(new) == "function")
end
function lazyPages.Snapshot(canvas)
	local keys = table.remove(lazyPages.spare) or {}
	for k, v in pairs(ns) do keys[k] = v end
	for k in pairs(keys) do
		if ns[k] == nil then keys[k] = nil end
	end
	local frames = {}
	local function Walk(frame)
		frames[frame] = true
		for _, region in ipairs({ frame:GetRegions() }) do frames[region] = true end
		for _, child in ipairs({ frame:GetChildren() }) do Walk(child) end
	end
	Walk(canvas)
	local snap = { keys = keys, frames = frames, canvas = canvas }
	local open = lazyPages.open
	open[#open + 1] = snap
	return snap
end
-- The build ended (ok: made in full): the snapshot let go, and what the build
-- changed handed to the builds still open; not ok: put back (lazyPages.PutBack).
function lazyPages.Close(snap, ok, name)
	local open = lazyPages.open
	for i = #open, 1, -1 do
		if open[i] == snap then table.remove(open, i) end
	end
	if not ok then lazyPages.PutBack(snap, name) end
	if ok and #open > 0 then
		local keys = snap.keys
		for k, v in pairs(ns) do
			if Changed(keys[k], v) then
				for _, other in ipairs(open) do other.keys[k] = v end
			end
		end
		for k, v in pairs(keys) do
			if ns[k] == nil and type(v) == "function" then
				for _, other in ipairs(open) do other.keys[k] = nil end
			end
		end
	end
	lazyPages.spare[#lazyPages.spare + 1] = snap.keys
	snap.keys = nil
end
function lazyPages.PutBack(snap, name)
	local keys, restored = snap.keys, 0
	for k, v in pairs(ns) do
		if Changed(keys[k], v) then
			ns[k] = keys[k]
			restored = restored + 1
		end
	end
	for k, v in pairs(keys) do
		if ns[k] == nil and type(v) == "function" then
			ns[k] = v
			restored = restored + 1
		end
	end
	local hidden = 0
	local frames, canvases = snap.frames, lazyPages.canvases
	local function Walk(frame)
		local regions = { frame:GetRegions() }
		for _, region in ipairs(regions) do
			if not frames[region] then
				region:Hide()
				hidden = hidden + 1
			end
		end
		for _, child in ipairs({ frame:GetChildren() }) do
			if not frames[child] then
				child:Hide()
				hidden = hidden + 1
			elseif not canvases[child] then -- (another page's, made apart: left as it is)
				Walk(child)
			end
		end
	end
	Walk(snap.canvas)
	local note = snap.canvas:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	-- (Mid-page: the parts made before the body (a hub's row of tabs, the
	-- title) stay at its top.)
	note:SetPoint("LEFT", 40, 0)
	note:SetPoint("RIGHT", -40, 0)
	note:SetJustifyH("LEFT")
	note:SetText(L["This page couldn't finish loading: the game stopped it partway. Type /reload to load it again."])
	note:Show()
	snap.canvas.buildFailedNote = note
	if ns.Log then
		ns.Log("load", ("settings page %s: its build stopped partway, put back (%d calls, %d parts hidden)")
			:format(tostring(name), restored, hidden))
	end
end
function lazyPages.Add(canvas, name, build)
	local made = false
	local entry = {}
	lazyPages.canvases[canvas] = true
	-- (true unless its build stopped partway: then the page is unusable, and
	-- callers stop there.)
	local function Make(why, ahead)
		if made then
			-- (Being made ahead: done now, unless asked from inside that build: its
			-- coroutine isn't suspended then, nor is it from a guarded draw in it
			-- (ns.GuardBuild), where resuming it failed over and over, a freeze.
			-- Checkup 2026-12-11.)
			local job = entry.job
			if job and lazyPages.job == job and coroutine.status(job.co) == "suspended" then
				lazyPages.Run(job, true)
			end
			return not entry.failed
		end
		made = true
		entry.made = true
		local snap = lazyPages.Snapshot(canvas)
		local function Ended(ok)
			if not ok then entry.failed = true end
			lazyPages.Close(snap, ok, name)
		end
		if ahead then
			entry.job = lazyPages.Start(name, build, why, canvas)
			entry.job.onEnd = Ended
			return true
		end
		local started = type(debugprofilestop) == "function" and debugprofilestop()
		local finished = false
		lazyPages.OffNav(canvas, ns.Guard, function()
			build()
			finished = true
		end)
		local ended = type(started) == "number" and debugprofilestop()
		if type(ended) == "number" and ns.Log then
			ns.Log("load", ("settings page %s made when first needed (%s) in %d ms"):format(name, why or "?",
				ended - started))
		end
		Ended(finished)
		return finished
	end
	-- (The page's own OnShow, set as it's made, kept here and run straight
	-- after, every show: set on the canvas it would drop the hooks put on it at
	-- login (ns.WatchSettingsCanvas's, for ns.OurSettingsShown; the gamepad
	-- UI's), as the stand-in has it, 2026-12-03, when every page went this way.
	-- Once in, a second call goes no further: the game's own caller of this
	-- one, with a HookScript on it, called it again, a C stack overflow, a
	-- player's log, 2026-11-26.)
	-- (Its OnHide the same way: Keybinds' stops listening for a key.)
	local ownShow, ownHide
	local SetScript = canvas.SetScript
	canvas.SetScript = function(self, script, fn, ...)
		if self == canvas and script == "OnShow" then
			ownShow = fn
			return
		elseif self == canvas and script == "OnHide" then
			ownHide = fn
			return
		end
		return SetScript(self, script, fn, ...)
	end
	canvas:HookScript("OnHide", function(self, ...)
		if ownHide then ownHide(self, ...) end
	end)
	local inFirstShow = false
	local function FirstShow(self, ...)
		if inFirstShow then return end
		inFirstShow = true
		-- (A page made before: the game's cursor was not told it is back (ns.PadRescan, Skin.lua); one made now was, by the
		-- frame OffNav made.)
		local wasMade = made
		local ok, err = pcall(Make, "opened")
		if wasMade and ns.PadRescan then ns.PadRescan() end
		-- (Its build stopped partway, Make false: its OnShow, if set, reads what
		-- it never made.)
		if ok and err ~= false and ownShow then ok, err = pcall(ownShow, self, ...) end
		inFirstShow = false
		if not ok then error(err, 0) end
	end
	SetScript(canvas, "OnShow", FirstShow)
	lazyPages.list[#lazyPages.list + 1] = Make
	entry.Make, entry.name = Make, name
	entry.canvas = canvas
	lazyPages.waiting[#lazyPages.waiting + 1] = entry
	return Make
end
-- Made ahead, one at a quiet moment each (2026-11-16: the HUD's alone till
-- then; Nameplates, Nameplate Style and Hover Groups took 100-200 ms on
-- their first opening). Checked each second: out of combat, the settings
-- closed, not casting, on no flight path, /cine debug loops not measuring,
-- standing still these last 5
-- seconds; then the next page not made yet is, and 3 more quiet seconds
-- before the one after. All made: the checks stop. (One opened before its
-- turn: made then, as before.)
function lazyPages.StartAhead()
	if lazyPages.ticker then return end
	local still = 0
	lazyPages.ticker = C_Timer.NewTicker(1, function()
		local settings = _G.SettingsPanel or _G.InterfaceOptionsFrame
		local casting = (UnitCastingInfo and UnitCastingInfo("player")) or (UnitChannelInfo and UnitChannelInfo("player"))
		local busy = InCombatLockdown() or ns.loopAudit or (settings and settings:IsShown()) or casting
			or (UnitOnTaxi and UnitOnTaxi("player")) or (GetUnitSpeed and GetUnitSpeed("player") or 0) > 0
		still = (busy or lazyPages.job) and 0 or still + 1
		if still < 5 then return end
		for _, entry in ipairs(lazyPages.waiting) do
			if not entry.made then
				entry.Make("ahead, standing still", true)
				still = 2
				return
			end
		end
		lazyPages.ticker:Cancel()
	end)
end
-- (For pages made in other files: ns.LazyPageBody(canvas, name, build).)
ns.LazyPageBody = lazyPages.Add
-- The pages still waiting to be made: all, or those of pages (search pages, { canvas = }).
function lazyPages.Waiting(pages)
	local wanted
	if pages then
		wanted = {}
		for _, page in ipairs(pages) do
			if page.canvas then wanted[page.canvas] = true end
		end
	end
	-- (A page's own canvas, or one inside it: a tab's.)
	local function Wanted(frame)
		while frame do
			if wanted[frame] then return true end
			frame = frame.GetParent and frame:GetParent()
		end
		return false
	end
	local list = {}
	for _, entry in ipairs(lazyPages.waiting) do
		if not entry.made and (not wanted or Wanted(entry.canvas)) then list[#list + 1] = entry end
	end
	return list
end
-- Makes them now (pages: just those pages'), and finishes one being made ahead.
function ns.MakeLazyPages(why, pages)
	if pages then
		for _, entry in ipairs(lazyPages.Waiting(pages)) do entry.Make(why) end
		local job = lazyPages.job
		for _, entry in ipairs(lazyPages.waiting) do
			if job and entry.job == job then entry.Make(why) end
		end
		return
	end
	for _, Make in ipairs(lazyPages.list) do Make(why) end
end
-- Makes them a few ms a frame (no one long freeze, 2026-11-22: the search with
-- most pages made on first open), then done(), and returns true. With nothing
-- waiting, or in a fight (made at once): false, and done isn't called (go on).
-- opts.rush: ms a frame, as many pages as fit (someone waits: the search);
-- opts.progress(entry): each page made, as it's done; opts.waiting(): false
-- once nobody waits any more, then the usual pace (asked once a frame).
local soon = { calls = {} }
-- (The page a call started, made now: told. Its job still running: not yet.)
function soon.Progress(call)
	local entry = call.current
	if not entry or (entry.job and lazyPages.job == entry.job) then return end
	call.current = nil
	if call.progress then ns.Guard(call.progress, entry) end
end
-- (Once a frame while calls wait: the first call's pages, one at a time.)
function soon.Step()
	local call = soon.calls[1]
	if not call then
		lazyPages.rushing = nil
		ns.SetOnUpdate(soon.frame, nil)
		return
	end
	local fight = InCombatLockdown()
	local rush = not fight and not ns.loopAudit and (not call.waiting or call.waiting()) and call.rush or nil
	lazyPages.rushing = rush and true or nil
	local start = debugprofilestop()
	repeat
		local job = lazyPages.job
		if job then
			if fight then
				lazyPages.Run(job, true) -- (a fight: finished at once)
			elseif rush then
				local left = rush - (debugprofilestop() - start)
				if left < 1 then return end
				lazyPages.frameBudget = left
				local ok, err = pcall(lazyPages.Run, job)
				lazyPages.frameBudget = nil
				if not ok then error(err, 0) end
				if lazyPages.job == job then return end -- (stopped at the frame's end: on next frame)
			else
				return -- (one at a time: lazyPages.stepper runs it)
			end
		end
		soon.Progress(call)
		local nextOne = lazyPages.Waiting(call.pages)[1]
		if not nextOne then
			table.remove(soon.calls, 1)
			if call.done then ns.Guard(call.done) end
			return
		end
		call.current = nextOne
		if fight then nextOne.Make(call.why) else nextOne.Make(call.why, true) end
	until not rush or debugprofilestop() - start >= rush
end
function ns.MakeLazyPagesSoon(why, pages, done, opts)
	if #lazyPages.Waiting(pages) == 0 and not lazyPages.job then return false end
	if InCombatLockdown() then
		ns.MakeLazyPages(why, pages)
		return false
	end
	soon.calls[#soon.calls + 1] = { why = why, pages = pages, done = done,
		rush = opts and opts.rush, progress = opts and opts.progress, waiting = opts and opts.waiting }
	soon.frame = soon.frame or CreateFrame("Frame")
	soon.run = soon.run or (ns.Profiled and ns.Profiled("Settings pages made for a search", soon.Step)) or soon.Step
	ns.SetOnUpdate(soon.frame, soon.run)
	return true
end
-- (The pages still waiting for pages (all: nil), for the search's "Searching N more pages".)
function ns.LazyPagesWaiting(pages) return #lazyPages.Waiting(pages) end
ns.lazyRush = lazyPages.RUSH
-- (A search's: the settings closed since, its pages go on at the usual pace.
-- It went on at 12 ms a frame while you played. Checkup 2026-12-11.)
function lazyPages.SettingsOpen()
	local settings = _G.SettingsPanel or _G.InterfaceOptionsFrame
	return settings and settings:IsShown() and true or false
end
-- (Left out of a partial index, BuildSearchIndex's opts.partial: the search
-- shows what's made so far while the rest is made.)
lazyPages.searchPrepare = function(pages) ns.MakeLazyPages("search", pages) end
ns.searchPrepare[#ns.searchPrepare + 1] = lazyPages.searchPrepare
ns.searchPrepare[#ns.searchPrepare + 1] = function(pages) ns.MakeShowBodies(pages) end -- (UI/ShowKit.lua)
-- What's new pages (WhatsNew.lua): their notes name every feature, so a match
-- there comes after every other (/cine find heal vision opened New Features
-- on its "Heal Vision" line, 2026-11-23).
local NEWS_PAGES = { ["New features"] = true, ["All changes"] = true }
-- opts.partial: no page made for it, only what's made read (the search box
-- while they're made); opts.quick: no refresh or prepare (a page just made,
-- read again); opts.named: page names count (default: more than one page).
local function BuildSearchIndex(pages, opts)
	if not (opts and opts.quick) then
		Refresh() -- (slider titles and some rows are only filled in on refresh)
		for _, prepare in ipairs(ns.searchPrepare) do
			if not (opts and opts.partial and prepare == lazyPages.searchPrepare) then prepare(pages) end
		end
	end
	local entries, keyed = {}, {}
	local named = not pages or #pages > 1 -- (pages to pick among: their names count too)
	if opts and opts.named ~= nil then named = opts.named end
	for _, page in ipairs(pages or searchPages) do
		local seen = {}
		-- (frame: the control the text is on, for its kind and setting in the
		-- results window, UI/Find.lua. buried: in a tab or section not open.)
		local function add(text, tip, rank, edges, frame, buried)
			text = SearchText(text)
			if not text or seen[text] then return end
			seen[text] = true
			tip = SearchText(tip)
			local kind = frame and frame.GetObjectType and frame:GetObjectType() or nil
			entries[#entries + 1] = { page = page, text = text, lower = text:lower(),
				tip = tip and tip:lower(), tipText = tip, rank = rank, edges = edges, order = #entries,
				news = NEWS_PAGES[page.key], kind = kind, buried = buried or nil,
				formerPage = frame and frame.searchFormerPage or nil,
				choice = frame and frame.searchChoice or nil, -- (one choice of a row: UI/Find.lua's Score)
				settingKey = frame and type(frame.settingKey) == "string" and frame.settingKey or nil }
		end
		if named then add(page.name or "Cinematic", nil, 0) end
		local function walk(frame, buried)
			-- (IsShown: the frame's own flag, so hidden rows are left out even on
			-- pages that aren't open)
			-- (A closed section's settings count: finding one opens it.)
			if frame.searchSkip or not (frame:IsShown() or frame.searchAlways) then return end
			buried = buried or (frame.openSection ~= nil and not frame.openWhenHidden) or not frame:IsShown()
			-- (A dropdown of ticks, TickDropdown: each tick's name and setting,
			-- landing on the dropdown; not the ticked names it shows.)
			if frame.searchKeys then
				local edges = frame.searchEdges or { top = frame, bottom = frame, left = frame, right = frame }
				for _, each in ipairs(frame.searchKeys) do
					if not keyed[each.key] then
						keyed[each.key] = { page = page, text = SearchText(each.label) or each.key, edges = edges }
					end
					add(each.label, each.tip, 1, edges, { settingKey = each.key,
						GetObjectType = function() return "CheckButton" end }, buried)
				end
				return
			end
			-- (A Show in grid row: row:<its rule's key>, GridRows.lua.)
			if frame.RowId then
				local ok, id = pcall(frame.RowId)
				if ok and type(id) == "string" and not keyed["row:" .. id] then
					keyed["row:" .. id] = { page = page, text = id,
						edges = { top = frame, bottom = frame, left = frame, right = frame } }
				end
			end
			local settingKey = frame.settingKey
			if type(settingKey) == "string" and not keyed[settingKey] then
				keyed[settingKey] = { page = page, text = SearchText(frame.searchLabel) or settingKey,
					edges = frame.searchEdges or { top = frame, bottom = frame, left = frame, right = frame } }
			end
			if frame.searchNote then -- (a page intro behind its "?")
				add(frame.searchNote, nil, 3, frame.searchEdges, nil, buried)
				return
			end
			if frame.searchLabel then
				add(frame.searchLabel, frame.searchTip, 1, frame.searchEdges, frame, buried)
				return
			end
			local tip = frame.searchTip -- (a button's or box's tooltip goes with its text)
			local texts = false
			for _, region in ipairs({ frame:GetRegions() }) do
				if region:GetObjectType() == "FontString" and not region.searchSkip and region:IsShown() then
					local text = region.searchLabel or region:GetText() -- (its own name where the page says less: GridRows.lua)
					local rank = (type(text) == "string" and #text <= 40) and 1 or 3
					add(text, tip, rank, { top = region, bottom = region, left = region, right = region }, frame, buried)
					tip, texts = nil, true
				end
			end
			-- (A button's own text with no text of its own among its parts: the
			-- offline stand-in's. In the game it's one of them, found above.)
			if not texts and frame.GetObjectType and frame:GetObjectType() == "Button" and frame.GetText then
				local text = frame:GetText()
				if type(text) == "string" and text ~= "" then
					add(text, tip, #text <= 40 and 1 or 3,
						{ top = frame, bottom = frame, left = frame, right = frame }, frame, buried)
				end
			end
			for _, child in ipairs({ frame:GetChildren() }) do
				walk(child, buried)
			end
		end
		-- (A page not made yet may have no content: a partial index.)
		if page.canvas.content then walk(page.canvas.content) end
		-- Every id on the page, shown or not (another tab's, a closed block's,
		-- a row's inside a labeled line, a part's own switch): /cine find
		-- reaches them all and opens what holds them (ShowMatch). Before, 278
		-- ids /cine debug ids lists found nothing, 2026-11-19.
		local function keyWalk(frame)
			if frame.searchSkip then return end
			for _, each in ipairs(frame.searchKeys or {}) do -- (TickDropdown's ticks)
				if not keyed[each.key] then
					keyed[each.key] = { page = page, text = SearchText(each.label) or each.key,
						edges = frame.searchEdges or { top = frame, bottom = frame, left = frame, right = frame } }
				end
			end
			local id = type(frame.settingKey) == "string" and frame.settingKey or nil
			if frame.RowId then
				local ok, rowId = pcall(frame.RowId)
				if ok and type(rowId) == "string" and not keyed["row:" .. rowId] then
					keyed["row:" .. rowId] = { page = page, text = rowId,
						edges = { top = frame, bottom = frame, left = frame, right = frame } }
				end
			end
			if id and not keyed[id] then
				if frame.hiddenSwitch then
					-- (A part's or tab's own switch, on a frame of its own: that
					-- part picked, then its tab or the page's header glows.)
					local host = frame:GetParent()
					keyed[id] = { page = page, text = L["Enable Page"],
						pageSwitch = pageSwitches[host] or { key = id },
						switchHost = host ~= page.canvas.content and host or nil }
				else
					keyed[id] = { page = page, text = SearchText(frame.searchLabel) or id,
						edges = frame.searchEdges or { top = frame, bottom = frame, left = frame, right = frame } }
				end
			end
			for _, child in ipairs({ frame:GetChildren() }) do keyWalk(child) end
		end
		if page.canvas.content then keyWalk(page.canvas.content) end
		-- (The page's Enable switch: its checkbox is hidden, the switch drawn
		-- in the page's header (RegisterPageSwitch), so the walk above never
		-- reaches it and /cine find handleSwing found nothing, 2026-11-16.)
		local switch = pageSwitches[page.canvas.content]
		if switch and not keyed[switch.key] then
			keyed[switch.key] = { page = page, text = L["Enable Page"], pageSwitch = switch }
		end
	end
	return entries, keyed
end

-- The best matches for what's typed, best first: UI/Find.lua's ns.SearchRank
-- (whole words, plurals, typos, the page's path, what kind of thing it is).
local function SearchMatches(index, query)
	return ns.SearchRank(index, query)
end

-- A brief glow over a found setting.
local function Highlight(canvas, edges)
	local glow = canvas.searchGlow
	if not glow then
		glow = CreateFrame("Frame", nil, canvas.content)
		glow.searchSkip = true
		local texture = glow:CreateTexture(nil, "OVERLAY")
		texture:SetAllPoints()
		texture:SetColorTexture(1, 0.82, 0, 0.25)
		ns.SetOnUpdate(glow, function(self, elapsed)
			self.time = self.time + elapsed
			if self.time >= 2.5 then
				self:Hide()
			else
				self:SetAlpha(math.min(1, 2.5 - self.time))
			end
		end)
		canvas.searchGlow = glow
	end
	-- (Over what it marks, however deep: a chip in a Nameplates kind sat over it, q2241 2026-12-26.)
	local on = edges.top.GetFrameLevel and edges.top or edges.top:GetParent()
	glow:SetFrameLevel(math.min(10000, math.max(canvas.content:GetFrameLevel() + 10, on:GetFrameLevel() + 5)))
	glow:ClearAllPoints()
	glow:SetPoint("TOP", edges.top, "TOP", 0, 3)
	glow:SetPoint("BOTTOM", edges.bottom, "BOTTOM", 0, -3)
	glow:SetPoint("LEFT", edges.left, "LEFT", -4, 0)
	glow:SetPoint("RIGHT", edges.right, "RIGHT", 6, 0)
	glow.time = 0
	glow:SetAlpha(1)
	glow:Show()
end

-- Hubs (below): HubTab(name) shows a page in its hub.
local HubAdd, HubTab

-- Opens a match's page, scrolled to it and highlighted. onPage: it's
-- already open (found by its own search box, or its hub's).
local function ShowMatch(entry, onPage)
	-- (The page opened first: opening it picks its hub's first icon, and after
	-- the tab below had picked the Names icon (a Names row, on the Nameplates
	-- page's canvas) that took it back to the Nameplates icon, the row hidden.
	-- /cine debug findtabs, 2026-11-20.)
	local canvas = entry.page.canvas
	-- Whatever holds it opened (a closed section, a folder tab, a Look box's
	-- tab: openSection), every one up from it, the outermost first. (Only
	-- the nearest till 2026-12-10: a Look box's Size tab inside a page's own
	-- tab, /cine find prdPowerHeight, had one more over it. Per find, a walk
	-- up ~10 parents, no table past the few holders.)
	local holders
	local object = entry.edges and entry.edges.top
	while object do
		if object.openSection then
			holders = holders or {}
			holders[#holders + 1] = object.openSection
		end
		object = object:GetParent()
	end
	local function Open()
		if not onPage then ns.OpenOptions(entry.page.key) end
		HubTab(entry.page.key) -- (a hub's page: its tab picked)
		for i = #(holders or {}), 1, -1 do holders[i]() end
	end
	Open()
	-- (Not shown once opened: opened again, once. Forever's gamepad UI, the
	-- window shut: the game shows its first line before ours, then ours, and
	-- the Cinematic page hidden on the way put the Style hub away (its
	-- OnHide, canvas.HideHubIn), so /cine find prdBack stopped on the Style
	-- tab's overview, the user's 2026-12-10. Opened again, the line is the
	-- current one: no bounce. Tools/offline/findcheck.lua's @pad.)
	-- (Seen shown once since Open(): never again. The player shutting the
	-- window during the looks (3 s) had it open again, checkup 2026-12-10,
	-- card Tools/audits/2026-12-10-find-reopen-shut.md.)
	local reopened, seen = false, false
	local function Shown()
		if reopened or seen or InCombatLockdown() then return false end
		if ns.Flag(canvas:IsVisible()) then
			seen = true
			return false
		end
		reopened = true
		Open()
		return true
	end
	-- (A page's Enable switch, in its header: made as the page shows, so
	-- looked up once it has.)
	if entry.pageSwitch then
		-- (A part's or tab's own switch, on its frame: its hub icon picked, or
		-- its folder tab clicked, or what holds it opened. Its tab glows below.)
		local host, hostTab = entry.switchHost, nil
		if host then
			local function TabFor(frame)
				if frame.containerHost == host then return frame end
				for _, child in ipairs({ frame:GetChildren() }) do
					local found = TabFor(child)
					if found then return found end
				end
			end
			hostTab = TabFor(canvas)
		end
		local function PickHost()
			if not host then return end
			-- (Its icon picked, and still not shown: a group icon's sub-tab
			-- (Unit Frames' Highlight), its tab clicked too. /cine find
			-- showInHighlight stayed on the Unit frames tab, q17b2 2026-12-10.)
			local picked = ns.ShowHubTileOfSwitch and ns.ShowHubTileOfSwitch(host)
			if picked and hostTab and not ns.Flag(host:IsVisible()) then
				hostTab:Click()
			elseif not picked and hostTab then
				hostTab:Click()
			end
			-- (Still not shown: what holds it opened, every one up from it, the
			-- outermost first, as below. Clicking a Settings sub-tab left the
			-- Cinematic page's Settings tab shut: tabOn:CineMode/settings:1 and
			-- tabOn:Keybinds:3 glowed nothing, the findcheck sweep 2026-12-10.)
			if not ns.Flag(host:IsVisible()) then
				local opens, object = {}, host
				while object and object ~= canvas do
					if object.openSection then opens[#opens + 1] = object.openSection end
					object = object:GetParent()
				end
				for i = #opens, 1, -1 do opens[i]() end
			end
		end
		PickHost()
		C_Timer.After(0.1, function()
			if Shown() then PickHost() end
			local header = entry.pageSwitch.header
			if hostTab and hostTab:IsVisible() then header = hostTab end
			canvas.scroll:SetVerticalScroll(0)
			-- (A page under tabs has no header switch, ns.DropPageHeader: it's on
			-- its tab, right-click, StylePages.lua's tab.switchPage. The glow sat
			-- where the hidden header was, past the tabs, 2026-11-18.)
			-- (Or none at all, or its page shared by two icons: the tab whose page's
			-- switch it is. /cine find handleNames glowed nothing on the Names
			-- icon, q17b2 2026-12-10.)
			if not (header and header:IsVisible()) then
				local key = entry.pageSwitch.key
				local function TabOf(frame)
					if frame.switchPage and frame:IsVisible() and (frame.switchPage == entry.page.key
						or (ns.PageSwitchKey and ns.PageSwitchKey(frame.switchPage) == key)) then
						return frame
					end
					for _, child in ipairs({ frame:GetChildren() }) do
						local found = TabOf(child)
						if found then return found end
					end
				end
				header = TabOf(canvas.content) or header
			end
			-- (Still none in sight, the part's own frame shown: it glows.
			-- showInHighlight's went on a hidden section's header, offline.)
			if not (header and header:IsVisible()) and host and host:IsVisible() then header = host end
			if header then Highlight(canvas, { top = header, bottom = header, left = header, right = header }) end
			ns.findSettledAt = GetTime() -- (for /cine debug findtabs, as below)
		end)
		return
	end
	if not entry.edges then return end
	-- (once the page has shown and sized itself; then looked at again: the
	-- scroll itself can move what's above it, Card Vision's preview docking
	-- small as the page scrolls, and its top rows ended up above the view,
	-- /cine debug pvpcard 2026-11-23. Each look scrolls to where it is now,
	-- till it's stayed put for three looks: a page made on first open takes
	-- longer than half a second to settle, run 6.)
	-- (A list that scrolls inside the page (a Look box's pages, between its
	-- tabs and its footer): scrolled first, just enough to show it. Before,
	-- /cine find prdBack glowed at the box's bottom edge, the slider cut off
	-- under it, 2026-12-10. Per look, a walk up ~10 parents.)
	local box -- (what holds the outermost such list: a Look box, Place shows its top)
	local function PlaceInner()
		local control = entry.edges.top
		local object = control:GetParent()
		box = nil
		-- (Never past the page's own canvas: a control outside its scroll
		-- walked on up into the Settings window's frames, and could scroll a
		-- ScrollFrame of the game's there. Checkup 2026-12-10, the same card.)
		while object and object ~= canvas.scroll and object ~= canvas do
			if object.GetObjectType and object:GetObjectType() == "ScrollFrame" and object.GetScrollChild then
				-- (Only as far as it takes to show it whole: moved to the list's
				-- top, a short tab's first rows went out of sight over an empty
				-- list, q9791's shot of prdPowerHeight.)
				-- (Its whole span: a slider's title on top, the bar under it,
				-- entry.edges.bottom. By the title alone the bar stayed under the
				-- box's footer, q930d's shot of prdBack.)
				local top, bottom = control:GetTop(), entry.edges.bottom:GetBottom()
				local viewTop, viewBottom = object:GetTop(), object:GetBottom()
				local range, now = ns.ScrollRange(object), object:GetVerticalScroll()
				if top and bottom and viewTop and viewBottom and range then
					local offset = now
					if top > viewTop then
						offset = now - (top - viewTop) - 8
					elseif bottom < viewBottom then
						offset = now + (viewBottom - bottom) + 8
					end
					offset = math.max(0, math.min(offset, range))
					if math.abs(offset - now) >= 1 then
						object:SetVerticalScroll(offset)
						if object.Thumb then object.Thumb() end -- (a Look box's bar)
					end
				end
				box = object:GetParent()
			end
			object = object:GetParent()
		end
	end
	local function Place()
		PlaceInner()
		local content, scroll = canvas.content, canvas.scroll
		local top, contentTop = entry.edges.top:GetTop(), content:GetTop()
		if not top or not contentTop then return nil end
		-- (In a box's list: the box's top, its tabs, in sight too while the
		-- control still fits. By the control's own top a Look box's Bar / Size /
		-- Border tabs went over the page's top, q1773's shot of prdPowerHeight.)
		local boxTop, bottom, viewTop, viewBottom = box and box:GetTop(), entry.edges.bottom:GetBottom(), scroll:GetTop(), scroll:GetBottom()
		if boxTop and bottom and viewTop and viewBottom and boxTop > top and boxTop - bottom < viewTop - viewBottom - 60 then
			top = boxTop
		end
		local offset = contentTop - top - 40
		local range = ns.ScrollRange(scroll)
		if not range then return nil end
		offset = math.max(0, math.min(offset, range))
		scroll:SetVerticalScroll(offset)
		return offset
	end
	local looks, still, last = 0, 0, nil
	local function Look()
		looks = looks + 1
		Shown()
		local offset = Place()
		still = (offset and last and math.abs(offset - last) < 1) and still + 1 or 0
		last = offset
		if still >= 3 or looks >= 30 then -- (settled, or 3 s at most)
			Highlight(canvas, entry.edges)
			-- (When, for /cine debug findtabs: it checks once it's settled. A
			-- fixed 1.5 s checked a gamepad find mid-scroll, qc9a0 2026-12-10.)
			ns.findSettledAt = GetTime()
			return
		end
		C_Timer.After(0.1, Look)
	end
	C_Timer.After(0.1, Look)
end

-- (For the results window, UI/Find.lua: a match opened as a click on it in
-- the search box would, and the index it ranks.)
ns.ShowSearchMatch = ShowMatch
ns.BuildSearchIndex = BuildSearchIndex

-- /cine find <words>: the settings search's matches for them, best first,
-- in the results window (a click opens one as clicking it in the search box
-- would: its page, scrolled to it, glowing). Returns the best's text, its
-- page's name ("page" for a page itself) and every match, or nil with
-- nothing found. Page|Page|words looks only on
-- pages with all those names (ns.PageOnPath), as the same words are on many
-- pages: Style|Names|fade time. After a pipe, the first word can be a page
-- too: Style|Names fade time (tried first, then as all words). (Pipes come
-- from the chat box doubled: any run of them splits.)
function ns.FindSetting(query, quiet)
	-- A setting's id (/cine find nfHealthPlayer), or a Show in row's
	-- (/cine find row:player): straight to its control.
	-- (A game setting's row on Help > Game Settings too: /cine find cvar:nameplateStyle.)
	-- (A tab's own switch too, tabOn:<its tab>, spaces and all: they fell to
	-- the word search, the findcheck sweep 2026-12-10.)
	local id = type(query) == "string" and (query:match("^%s*([%w_]+)%s*$") or query:match("^%s*(row:%S+)%s*$")
		or query:match("^%s*(cvar:%S+)%s*$") or query:match("^%s*(tabOn:.-)%s*$"))
	-- (A Nameplates row's setting too, as customMark1Size: ns.MarkRowDefault.)
	-- (A setting with no default but under a page's switch too: Combat Text
	-- Style's own words, ct_missParry_Word (empty = the game's). They fell to
	-- the word search, the findcheck sweep 2026-12-10. A table read.)
	if id and (ns.DEFAULTS[id] ~= nil or id:find("^row:") or id:find("^cvar:") or id:find("^tabOn:")
		or (ns.MarkRowDefault and ns.MarkRowDefault(id) ~= nil) or (ns.PageSwitchOf and ns.PageSwitchOf(id)))
		and ns.OpenSettingByKey then
		local text, pageName = ns.OpenSettingByKey(id)
		if text then return text, pageName end
	end
	if type(query) ~= "string" then return nil end
	local parts = {}
	for part in (type(query) == "string" and query or ""):gmatch("[^|]+") do
		part = part:match("^%s*(.-)%s*$"):lower()
		if part ~= "" then parts[#parts + 1] = part end
	end
	local words = table.remove(parts)
	if not words then return nil end
	-- Every match, ranked (ns.SearchRank), listed in the results window
	-- (UI/Find.lua) to pick from, the best first. (quiet: ranked only, no
	-- window: the offline checks.)
	local function Ranked(text)
		local pages
		if #parts > 0 then
			pages = {}
			for _, page in ipairs(searchPages) do
				if ns.PageOnPath(page.key, parts) then pages[#pages + 1] = page end
			end
			if #pages == 0 then return {} end
		end
		return ns.SearchRank(BuildSearchIndex(pages), text)
	end
	local results
	local first, rest = words:match("^(%S+)%s+(.+)$")
	if first and #parts > 0 then
		parts[#parts + 1] = first
		results = Ranked(rest)
		parts[#parts] = nil
		if not results[1] then results = nil end
	end
	results = results or Ranked(words)
	if not quiet and ns.ShowFindResults then ns.ShowFindResults(query, results) end
	local best = results[1]
	if not best then return nil end
	return best.title or best.text, best.rank == 0 and L["page"] or best.page.name or "Cinematic", results
end

local SEARCH_ROWS = 12

-- The search box, with its matches listed in a box below it (over the page).
-- pages: searches just those (a sub-page's or hub's box, top right beside Reset page).
local function CreateSearch(canvas, parent, pages)
	local page = pages and true -- (a box for some pages, not the main one)
	local named = not pages or #pages ~= 1 -- (matches show their page's name; a hub's list grows)
	local ok, box = pcall(CreateFrame, "EditBox", nil, parent, "SearchBoxTemplate")
	if not ok or not box then
		box = ns.SkinEditBox(CreateFrame("EditBox", nil, parent, "InputBoxTemplate"))
	end
	box:SetSize(page and 180 or 260, 20)
	box:SetAutoFocus(false)
	box.searchSkip = true
	if box.Instructions then
		box.Instructions:SetText(page and L["Search this page"] or L["Search Cinematic's settings"])
	end

	local list = CreateFrame("Frame", nil, parent)
	list.searchSkip = true
	if page then
		list:SetPoint("TOPRIGHT", box, "BOTTOMRIGHT", 2, -2)
		list:SetWidth(420)
	else
		list:SetPoint("TOPLEFT", box, "BOTTOMLEFT", -6, -2)
		list:SetWidth(580)
	end
	list:SetFrameLevel(parent:GetFrameLevel() + 20)
	list:EnableMouse(true) -- (clicks don't reach the settings underneath)
	list:Hide()
	local border = list:CreateTexture(nil, "BACKGROUND")
	border:SetAllPoints()
	border:SetColorTexture(0.45, 0.38, 0.2, 1)
	local bg = list:CreateTexture(nil, "BORDER")
	bg:SetPoint("TOPLEFT", 1, -1)
	bg:SetPoint("BOTTOMRIGHT", -1, 1)
	bg:SetColorTexture(0.05, 0.05, 0.05, 0.97)

	local rows, matches, index = {}, {}, nil
	local searching = false -- (pages still being made for it: ns.MakeLazyPagesSoon)
	-- (Meanwhile: the index of what's made, its matches shown at once and again
	-- as pages are made. { byPage = page's entries, entries, left = pages to
	-- make, dirty = pages made since, at = when last read }. 2026-12-11: 9 s of
	-- "Searching..." with nothing shown, the user's log.)
	local partial
	local function Row(i)
		if rows[i] then return rows[i] end
		local row = CreateFrame("Button", nil, list)
		row:SetHeight(20)
		row:SetPoint("TOPLEFT", 4, -4 - (i - 1) * 20)
		row:SetPoint("RIGHT", -4, 0)
		local hl = row:CreateTexture(nil, "HIGHLIGHT")
		hl:SetAllPoints()
		hl:SetColorTexture(1, 1, 1, 0.1)
		row.text = Label(row, "GameFontHighlight")
		row.text:SetPoint("LEFT", 6, 0)
		row.text:SetPoint("RIGHT", -6, 0)
		row.text:SetWordWrap(false)
		row:SetScript("OnClick", function(self)
			if not self.entry then return end
			list:Hide()
			box:ClearFocus()
			ShowMatch(self.entry, page)
		end)
		rows[i] = row
		return row
	end

	-- The matches from offset on; the mouse wheel scrolls through the rest.
	local offset = 0
	local function Draw()
		local shown = math.min(#matches - offset, SEARCH_ROWS)
		for i = 1, shown do
			local entry, row = matches[offset + i], Row(i)
			local text = entry.title or entry.text -- (a page's own name: UI/Find.lua)
			if #text > 70 then text = ns.Utf8Cut(text, 67) .. "..." end
			row.entry = entry
			row.text:SetText(not named and text or
				("|cffffd100" .. (entry.page.name or "Cinematic") .. ":|r  " .. text))
			row:Show()
		end
		local lines = shown
		local below = #matches - offset - shown
		if #matches == 0 or below > 0 or searching then
			lines = lines + 1
			local row = Row(lines)
			row.entry = nil
			-- (Pages still being made: what's found so far above, more coming.)
			row.text:SetText(searching and (partial and partial.left > 0
					and ("|cff808080" .. L["Searching %d more pages..."]:format(partial.left) .. "|r")
					or L["|cff808080Searching...|r"])
				or #matches == 0 and L["|cff808080Nothing found|r"] or
				("|cff808080" .. L["Scroll for %d more"]:format(below) .. "|r"))
			row:Show()
		end
		for i = lines + 1, #rows do rows[i]:Hide() end
		list:SetHeight(lines * 20 + 8)
	end
	list:EnableMouseWheel(true)
	list:SetScript("OnMouseWheel", function(_, delta)
		offset = math.max(0, math.min(offset - delta, #matches - SEARCH_ROWS))
		Draw()
	end)

	-- The partial index's pages put together again, in the pages' order (a
	-- new table: SearchRank prepares each index once).
	local function Combine()
		local entries = {}
		for _, each in ipairs(pages or searchPages) do
			for _, entry in ipairs(partial.byPage[each] or {}) do
				entry.order = #entries
				entries[#entries + 1] = entry
			end
		end
		partial.entries = entries
	end
	-- (Read again: the pages given, or every page; each page's entries apart.)
	local function ReadPages(list, opts)
		for _, each in ipairs(list) do partial.byPage[each] = nil end
		for _, entry in ipairs((BuildSearchIndex(list, opts))) do
			local own = partial.byPage[entry.page]
			if not own then
				own = {}
				partial.byPage[entry.page] = own
			end
			own[#own + 1] = entry
		end
		Combine()
		partial.at = GetTime()
	end
	-- (Which search page a made page is on: its canvas, or one it's inside, a tab's.)
	local function PageFor(made)
		while made do
			for _, each in ipairs(pages or searchPages) do
				if each.canvas == made then return each end
			end
			made = made.GetParent and made:GetParent() or nil
		end
	end
	local Update
	-- A page made: read again, at most every quarter second (the rest at the
	-- next, or the full index at the end).
	local function Progressed(entry)
		if not partial then return end
		partial.left = ns.LazyPagesWaiting(pages)
		local page = PageFor(entry.canvas)
		if page then partial.dirty[page] = true end
		if not list:IsShown() or GetTime() - partial.at < 0.25 then
			if list:IsShown() then Draw() end -- (the count)
			return
		end
		local dirty = {}
		for each in pairs(partial.dirty) do dirty[#dirty + 1] = each end
		partial.dirty = {}
		if #dirty > 0 then ReadPages(dirty, { partial = true, quick = true, named = named }) end
		Update(true)
	end
	local enterWhenDone = false
	local Enter
	-- (keep: the same words read again as pages are made, the list left where
	-- it's scrolled to. Else, new words: from the top.)
	function Update(keep)
		local query = (box:GetText() or ""):match("^%s*(.-)%s*$")
		if query == "" then
			list:Hide()
			return
		end
		if not index and not searching then
			-- (Pages made on first open: made first, 12 ms a frame; what's made
			-- searched meanwhile, "Searching N more pages..." under it.)
			searching = ns.MakeLazyPagesSoon("search", pages, function()
				searching, partial = false, nil
				if list:IsShown() then Update(true) end
				if enterWhenDone then
					enterWhenDone = false
					Enter()
				end
			end, { rush = ns.lazyRush, progress = Progressed, waiting = lazyPages.SettingsOpen })
			if searching then
				partial = { byPage = {}, dirty = {}, left = ns.LazyPagesWaiting(pages), at = 0 }
				ReadPages(pages or searchPages, { partial = true, named = named })
			end
		end
		if searching then
			matches = SearchMatches(partial.entries, query)
			offset = keep and math.max(0, math.min(offset, #matches - SEARCH_ROWS)) or 0
			Draw()
			list:Show()
			return
		end
		index = index or BuildSearchIndex(pages)
		matches = SearchMatches(index, query)
		offset = keep and math.max(0, math.min(offset, #matches - SEARCH_ROWS)) or 0
		Draw()
		list:Show()
	end

	-- (Enter pressed while pages were made is for the words as they were:
	-- typed in or clicked into again, it's dropped. It opened the results
	-- mid-typing. Checkup 2026-12-11.)
	box:HookScript("OnTextChanged", function() -- (not Update itself: the box would be its keep)
		enterWhenDone = false
		Update()
	end)
	-- A fresh look at the pages each time you start searching, and the
	-- matches back for what's still typed there.
	box:HookScript("OnEditFocusGained", function()
		index, enterWhenDone = nil, false
		Update()
	end)
	-- (The main box: every match in the results window, UI/Find.lua, to
	-- pick from. A page's or hub's own box: its best, as before. Pages still
	-- being made: once they are, on every page.)
	function Enter()
		local query = (box:GetText() or ""):match("^%s*(.-)%s*$")
		if searching and query ~= "" then
			enterWhenDone = true
			return
		end
		if not page and query ~= "" and ns.ShowFindResults and index then
			list:Hide()
			ns.ShowFindResults(query, matches)
		elseif matches[1] and list:IsShown() then
			list:Hide()
			ShowMatch(matches[1], page)
		end
	end
	box:HookScript("OnEnterPressed", function(self)
		self:ClearFocus()
		Enter()
	end)
	box:HookScript("OnEscapePressed", function(self)
		self:SetText("")
		self:ClearFocus()
	end)
	canvas:HookScript("OnHide", function() list:Hide() end)
	-- (For Dev/SearchSpeedTest.lua: still making pages, matches shown, pages
	-- left, the best match's text, the list, how far it's scrolled. No table
	-- made.)
	box.SearchState = function()
		local best = matches[1]
		return searching, #matches, partial and partial.left or 0, best and (best.title or best.text), list, offset
	end
	return box
end

-- The old main page's settings: a frame with nothing on it that they're counted on, named Cinematic still
-- (ns.PageSettings, the profile modules' Cinematic/General). Their controls: Settings > + More (UI/SettingsPage.lua).
-- (No Enable Cinematic box: off is the game's AddOns list, or /cine, which asks and reloads with it off there.
-- ns.TurnOffCompletely.)
function PageMakers.CreatePanel()
	panel = CreateFrame("Frame")
	panel:Hide()
	panel:SetSize(600, 1)
	panel.pageName = "Cinematic" -- (ns.PageSettings)
	SetSection(panel, L["General"])
	for _, key in ipairs({ "minimapButton", "minimapHelper", "slashComplete", "menuBacking", "fadeUI" }) do RecordKey(panel, key) end
	if AddonCompartmentFrame then RecordKey(panel, "addonCompartment") end
	if ns.isForever then RecordKey(panel, "shareData") end
end

-- Each sub-page by name, for ns.OpenOptions: its category, or its frame on
-- clients with the old options window.
local subpages = {}

-- The left list, top down, by English name: hubs and plain pages. Entries are
-- queued as they're made and handed to the game in this order when setup ends
-- (menu.Flush), so the order of the Create calls doesn't matter. One not named
-- here goes last; a hub under another (hub.under) right under that one.
-- (The user's order, 2026-12-06: Interface, Cameras, Atmosphere, Visions,
-- Profiles, Addons, Help & Community, Dev; Style and Quality of life, not
-- shown then, kept next to the line they followed. Profiles a tab of the
-- Cinematic page's Settings since 2026-12-08, no line.)
-- (Addons: the Interface hub's Addons band since 2026-12-09, no line of its own.)
local menu = { order = { "UI Manager", "Camera", "Atmosphere", "Visions", "Style",
	"Quality of life", "Help", "Dev" }, queue = {} } -- (Community in Help since 2026-12-05)
-- The parts you can leave out (Modules.lua), each with its hub's line. Left
-- out, its line isn't made, nor any under it (bands, icons): the user,
-- 2026-12-05, "hide unloaded sections from the left nav". Loading one takes a
-- reload, and lines are made once at login, so a line never comes or goes
-- while the list shows (Forever: a line taken out live taints the list,
-- favorites-left-list). Its pages open the Cinematic page's Settings >
-- Unloaded tab instead (ns.OpenOptions), where it's loaded again.
-- (Style left out with Visions loaded: no line either, the user 2026-12-06,
-- "style should not show in the left nav when not loaded"; the Visions'
-- looks are tabs in the Visions hub then, PageGroups.)
ns.PART_HUBS = { { part = "visions", hub = "Visions" }, { part = "style", hub = "Style" },
	{ part = "atmosphere", hub = "Atmosphere" }, { part = "cameras", hub = "Camera" },
	{ part = "qol", hub = "Quality of life" } } -- (its Wheels band too)
menu.hidden = {} -- (key -> true: a line not made, a left-out part's or one under it)
-- Hubs with no line of their own, shown inside the Cinematic page under their
-- tab instead (menu.HubFrameInto). None since 2026-12-26: Style, the only one
-- (2026-12-09), is one page with a line of its own again, right after Visions.
-- Not menu.hidden: their pages are there, ns.OpenOptions opens them on the Cinematic page.
menu.inPage = {}
-- Whether a line's page is a left-out part's (its hub, or a line under it).
function menu.LeftOut(key, parent)
	if parent then return menu.hidden[parent] == true end
	for _, each in ipairs(ns.PART_HUBS) do
		if each.hub == key then
			return not ns.ModuleLoaded(each.part)
		end
	end
	return false
end
-- (Whether a hub's part is left out, for pages built away from menu: the
-- Cinematic page's tabs and Settings > Unloaded.)
function ns.HubLeftOut(hubName)
	for _, each in ipairs(ns.PART_HUBS) do
		if each.hub == hubName then return not ns.ModuleLoaded(each.part) end
	end
	return false
end
-- (Every line not made, sorted: /cine debug loadparts.)
function ns.LeftListHiddenLines()
	local list = {}
	for key in pairs(menu.hidden) do list[#list + 1] = key end
	table.sort(list)
	return list
end
do
	local function Register(entry)
		if menu.LeftOut(entry.key, entry.parent) then
			menu.hidden[entry.key] = true
			return
		end
		-- (A hub shown in the Cinematic page: no line; subpages keeps its frame.)
		if menu.inPage[entry.key] and not entry.parent then return end
		if category and Settings and Settings.RegisterCanvasLayoutSubcategory then
			local parentSub = entry.parent and subpages[entry.parent] or category
			local sub = Settings.RegisterCanvasLayoutSubcategory(parentSub, entry.frame, entry.shown)
			Settings.RegisterAddOnCategory(sub)
			-- (Never a line hidden with redirectCategory, the game's list's own way
			-- to skip one: with the gamepad UI on every page our code opened then
			-- gave "Interface action failed" lines, Style's 10 in 4 picks against 0
			-- (stylelinepad, q6e7e/qe0d3, 2026-12-05). A left-out line isn't made.)
			subpages[entry.key] = sub
		elseif InterfaceOptions_AddCategory then
			InterfaceOptions_AddCategory(entry.frame)
		end
	end
	-- key: its subpages name; parent: the hub it's under, or nil (Cinematic).
	-- After setup (menu.flushed), straight in at the bottom.
	function menu.Add(key, frame, shown, parent)
		subpages[key] = frame
		menu.parentOf[key] = parent -- (AutoFold: the lines it's under)
		-- (Every line with lines under it folds as you leave it, 2026-12-06, the
		-- user: "leaving a section should close it"; Camera stayed open.)
		if parent then menu.fold[parent] = true end
		local entry = { key = key, frame = frame, shown = shown, parent = parent }
		if menu.flushed then Register(entry) else menu.queue[#menu.queue + 1] = entry end
	end
	function menu.Flush()
		local done = {}
		local function Put(entry)
			if done[entry] then return end
			done[entry] = true
			Register(entry)
			for _, child in ipairs(menu.queue) do
				if child.parent == entry.key then Put(child) end
			end
		end
		for _, key in ipairs(menu.order) do
			for _, entry in ipairs(menu.queue) do
				if entry.key == key and not entry.parent then Put(entry) end
			end
		end
		for _, entry in ipairs(menu.queue) do
			if not entry.parent then Put(entry) end
		end
		menu.flushed, menu.queue = true, {}
	end
	-- Interface, Visions, Style and Quality of Life open in the left list as one of
	-- their pages shows, and fold again as you go elsewhere (2026-11-16); so
	-- do their group lines (Combat...) and Wheels under them: a line open
	-- while the page shown is it or one under it. The game's list: a
	-- category's SetExpanded (the list shows it once the game makes it again). (Its names unchecked on
	-- each client: /cine log says what it found, once.)
	menu.parentOf, menu.fold = {}, { ["UI Manager"] = true, Visions = true, Style = true, ["Quality of life"] = true }
	local logged
	-- Never in a fight (2026-11-20): the list made again from our code then has
	-- every line call the gamepad UI's cursor code, blocked in fights (Forever:
	-- a yellow "Interface action failed" per line, 2041 in one fight). The
	-- newest page asked for is folded to as the fight ends.
	local foldAfterFight, foldWatch
	local Fold
	local function FoldAfterFight(current)
		foldAfterFight = current
		if not foldWatch then
			foldWatch = CreateFrame("Frame")
			foldWatch:SetScript("OnEvent", function(self)
				self:UnregisterEvent("PLAYER_REGEN_ENABLED")
				local page = foldAfterFight
				foldAfterFight = nil
				if page then
					local ok, err = pcall(Fold, page)
					if not ok and ns.Log then ns.Log("error", "left list fold after fight: " .. tostring(err)) end
				end
			end)
		end
		foldWatch:RegisterEvent("PLAYER_REGEN_ENABLED")
	end
	-- (For ListFoldTest.lua: the page waiting for the fight's end, if any.)
	function ns.LeftListFoldWaiting() return foldAfterFight end
	-- (The lines opened and folded for current; true if any changed.)
	local function FoldTo(open)
		local changed = false
		for key in pairs(menu.fold) do
			local category = subpages[key]
			if type(category) == "table" and category.SetExpanded then
				local inside = open[key] or false
				local now = category.IsExpanded and category:IsExpanded() or category.expanded or false
				if (now and true or false) ~= inside then
					category:SetExpanded(inside)
					changed = true
				end
			end
		end
		return changed
	end
	local function OpenPath(current)
		local open = {}
		for key, category in pairs(subpages) do
			if category == current then
				while key do
					open[key] = true
					key = menu.parentOf[key]
				end
				break
			end
		end
		return open
	end
	-- A line clicked (2026-11-21): folded before the game's own click runs.
	-- The game makes its list again on a pick only if the line picked is open
	-- (or a line it's under was folded); Fold runs after that
	-- (Settings.CategoryChanged), so a group line clicked showed its arrow
	-- open and no lines under it. Folded here first, the game's own pick makes
	-- the list (no list made from our code); a page line that changed others'
	-- folds says open too, so the list is made then as well. Not in a fight.
	function menu.FoldBeforeClick(current)
		if InCombatLockdown() or type(current) ~= "table" then return false end
		-- (/cine debug listfold's control step: the game's click alone.)
		if ns.testNoFoldBeforeClick then return false end
		local changed = FoldTo(OpenPath(current))
		-- (Cinematic's own line: every group folds; the game makes the list
		-- again itself if the line is open, and a folded one stays folded.)
		if current == ns.settingsCategory then return changed end
		if changed and current.SetExpanded and not (current.IsExpanded and current:IsExpanded()) then
			current:SetExpanded(true)
		end
		return changed
	end
	function Fold(current)
		if InCombatLockdown() then return FoldAfterFight(current) end
		local list = SettingsPanel and SettingsPanel.GetCategoryList and SettingsPanel:GetCategoryList()
		-- (The page shown's line and every line it's under, by key.)
		local open = OpenPath(current)
		FoldTo(open)
		-- (Not made again from here, 2026-11-20: the list made by our code stays
		-- written by us all session (/cine debug taintopen: its view and data
		-- provider, 76 fields), and Escape > Options in a fight read it, so every
		-- settings line's gamepad call was blocked (1756 yellow lines). The groups
		-- fold the next time the game makes its list again, or as you click them.)
		if not logged and ns.Log then
			logged = true
			local probe = subpages["UI Manager"]
			ns.Log("ui", ("left list fold: SetExpanded %s, IsExpanded %s, list %s, CreateCategories %s, " ..
				"SetCurrentCategory %s, found %s"):format(tostring(type(probe) == "table" and probe.SetExpanded ~= nil),
				tostring(type(probe) == "table" and probe.IsExpanded ~= nil), tostring(list ~= nil),
				tostring(list ~= nil and list.CreateCategories ~= nil),
				tostring(list ~= nil and list.SetCurrentCategory ~= nil), tostring(next(open) ~= nil)))
		end
	end
	-- An icon picked in its hub (2026-11-16): its line in the left list lit
	-- (the list's own highlight; the page the settings show stays the hub's),
	-- the lines it's under opened. (The hub's own line for every page since 2026-12-26: none has a line under it.)
	function menu.MarkLine(hubName)
		local key = hubName
		if menu.inPage[hubName] then return end -- (no line: shown in the Cinematic page)
		local category = subpages[key]
		if type(category) ~= "table" or menu.hidden[key] then return end -- (no line: its part left out)
		-- (Its groups opened only, 2026-11-16: the list's SetCurrentCategory lit
		-- the line but left the settings showing the page they had, so a line's
		-- borrowed hub frame was never handed back: two hubs drawn at once.)
		local ok, err = pcall(Fold, category)
		if not ok and ns.Log then ns.Log("error", "left list line: " .. tostring(err)) end
		-- The line itself picked too (2026-11-16): the settings' own
		-- SelectCategory, so the old line hides (handing the hub frame back)
		-- and this one shows (taking it, its icon already the current one).
		-- Without it the old line stayed lit, or none did when its group
		-- just folded away. menu.lineNow: each hub's, for ns.OpenOptions.
		menu.lineNow[hubName] = category
		local panel = SettingsPanel
		if menu.selecting or not (panel and panel.SelectCategory and panel:IsShown()) then return end
		-- (Not in a fight either way: picking a line can make the list again, Fold.)
		if InCombatLockdown() then return end
		if panel.GetCurrentCategory and panel:GetCurrentCategory() == category then return end
		menu.selecting = true
		ok, err = pcall(ns.PickSettingsCategory, panel, category)
		menu.selecting = nil
		if not ok and ns.Log then ns.Log("error", "left list pick: " .. tostring(err)) end
	end
	menu.lineNow = {}
	-- Cinematic's lines in the left list fold with gold arrows, not the game's
	-- +/- (2026-11-16): each line's own toggle kept, just see-through (still
	-- what's clicked), our arrow over it, right while folded, down while
	-- open. Only on our lines: the list's buttons are shared with every
	-- addon's, so a reused one gets its +/- back. Looked over a few times a
	-- second while the settings are open (their list made again often).
	-- (The list's parts unchecked on each client: /cine log says what it
	-- found, once.)
	local ARROW = ns.HELP_DISC:gsub("HelpDisc$", "ListArrow")
	local arrowLogged
	-- (A line's category: on it, or in its element data however deep the list
	-- keeps it. ours: the categories to find.)
	local function CategoryOf(button, ours)
		local tried = { button.category, button.GetCategory and button:GetCategory() or nil }
		local data = button.GetElementData and button:GetElementData()
		local function Add(each)
			if type(each) ~= "table" then return end
			tried[#tried + 1] = each
			tried[#tried + 1] = each.category
			tried[#tried + 1] = each.data
			if type(each.data) == "table" then tried[#tried + 1] = each.data.category end
			if each.GetData then
				local ok, inner = pcall(each.GetData, each)
				if ok and type(inner) == "table" then
					tried[#tried + 1] = inner
					tried[#tried + 1] = inner.category
				end
			end
		end
		Add(data)
		for _, each in pairs(tried) do
			if type(each) == "table" and ours[each] then return each end
		end
		return nil, data
	end
	local function ToggleOf(button)
		if button.Toggle then return button.Toggle end
		-- (Else the small button on the line: the +/-.)
		for _, child in ipairs({ button:GetChildren() }) do
			if child.IsObjectType and child:IsObjectType("Button") and (child:GetWidth() or 99) <= 24 then return child end
		end
	end
	-- Guide lines and the lit path (2026-12-06, the user picked "lines + lit
	-- path" from a mock): a thin gold line down from each open arrow of ours,
	-- a tick to each line under it, so what's under what reads at a glance; the
	-- line from a group down to the page shown brighter, and the labels of the
	-- lines it's under gold. Drawn on each line as the arrows are, from the
	-- game's layout (Blizzard_CategoryList: lines 20 tall, 2 apart, 10 more in
	-- per level, the toggle 9 in and 22 wide: its arrow's middle 20 in). No
	-- line from Cinematic's own line (the game's +/- is there). Textures made
	-- once a line and kept; nothing made per look.
	-- (A line's place among its parent's lines drawn, and how many there are.)
	function menu.GuideIndex(parent, child)
		local subs = parent.GetSubcategories and parent:GetSubcategories()
		if type(subs) ~= "table" then return nil, 0 end
		local at, count = nil, 0
		for _, each in ipairs(subs) do
			if not each.redirectCategory then
				count = count + 1
				if each == child then at = count end
			end
		end
		return at, count
	end
	-- (The line under parent that the page shown is in, or is: nil if none.)
	function menu.GuidePathChild(parent, shown)
		local each = shown
		while type(each) == "table" and each.GetParentCategory do
			local up = each:GetParentCategory()
			if up == parent then return each end
			each = up
		end
	end
	-- (One bar of a line's guides, n-th: x, y from its top left, y down.)
	function menu.GuideBar(button, n, x1, y1, x2, y2, lit)
		local pool = button.cineGuides
		if not pool then
			pool = {}
			button.cineGuides = pool
		end
		local tex = pool[n]
		if not tex then
			tex = button:CreateTexture(nil, "ARTWORK")
			tex:SetColorTexture(1, 0.82, 0, 1)
			pool[n] = tex
		end
		tex:ClearAllPoints()
		tex:SetPoint("TOPLEFT", button, "TOPLEFT", x1, -y1)
		-- (At least a screen pixel thick: 1 unit is under one at a small UI scale.)
		local thin = 1
		local PixelUtil = _G.PixelUtil
		if PixelUtil and PixelUtil.GetPixelToUIUnitFactor and button.GetEffectiveScale then
			local scale = button:GetEffectiveScale()
			if scale and scale > 0 then thin = math.max(1, PixelUtil.GetPixelToUIUnitFactor() / scale) end
		end
		tex:SetSize(math.max(thin, x2 - x1), math.max(thin, y2 - y1))
		tex:SetAlpha(lit and menu.GUIDE_LIT or menu.GUIDE_DIM)
		tex:Show()
	end
	-- (How strong: the path to the page shown, and every other line. Dim 0.12
	-- since 2026-12-06, the user on a long open group: "a little bit more
	-- faded? its just a lot sometimes"; 0.22 before.)
	menu.GUIDE_LIT, menu.GUIDE_DIM = 0.5, 0.12
	-- (The rounded turn from a line into a tick: size units square, its top
	-- left at x, y. Textures/ListElbow: white, a quarter circle 1 unit wide at
	-- this size, tinted as the bars.)
	menu.ELBOW_SIZE = 6
	menu.ELBOW = ns.HELP_DISC:gsub("HelpDisc$", "ListElbow")
	function menu.GuideElbow(button, x, y, size, lit)
		local tex = button.cineElbow
		if not tex then
			tex = button:CreateTexture(nil, "ARTWORK")
			tex:SetTexture(menu.ELBOW)
			tex:SetVertexColor(1, 0.82, 0, 1)
			button.cineElbow = tex
		end
		tex:ClearAllPoints()
		tex:SetPoint("TOPLEFT", button, "TOPLEFT", x, -y)
		tex:SetSize(size, size)
		tex:SetAlpha(lit and menu.GUIDE_LIT or menu.GUIDE_DIM)
		tex:Show()
	end
	-- (A label gold while the page shown is under its line, else the color
	-- of the font the game gave it. Set from scratch on every call, nothing
	-- remembered: till 2026-12-07 a flag said what to put back, and now and
	-- then a line stayed gold with another page shown (the user's shot:
	-- Visions and Addons gold, Profiles shown; never reproduced). Called on
	-- each paint, and after each of the game's own font sets on the line
	-- (UpdateStateInternal: hover, picked, a line reused), so its color is
	-- never the game's or a stale one for long.)
	local function LineCategory(button)
		local data = button.GetElementData and button:GetElementData()
		local inner = type(data) == "table" and data.data
		return type(inner) == "table" and inner.category or nil
	end
	-- (Numbers checked: an error here would stop the whole paint, arrows and click hooks too.)
	local function IsGold(r, g, b)
		return type(r) == "number" and type(g) == "number" and type(b) == "number"
			and math.abs(r - 1) < 0.02 and math.abs(g - 0.82) < 0.02 and b < 0.02
	end
	function menu.GuideTint(button)
		if button.cineEnd and button.cineEnd:IsShown() then menu.PlaceEnd(button) end
		local label = button.Label
		if not (label and label.SetTextColor and label.GetTextColor) then return end
		local line = LineCategory(button)
		if line == nil then return end -- (not a page's line: a header, left alone)
		-- (Another addon's or Blizzard's line keeps the color it has, unless this
		-- pooled button still holds one we set: that one goes back to its font's
		-- (the font set keeps the color on Forever). Till 2026-12-10 every line
		-- was set to its font's color, another addon's own color lost.)
		local mine = menu.ours ~= nil and menu.ours[line] == true
		if not mine and not button.cineTinted then return end
		-- (Gold worked out here and now, from the page shown, never kept on the
		-- button: one reused for another line, or the page moved, before our
		-- next paint, is right at once. menu.ours: our lines, kept by each paint.)
		local shown = SettingsPanel and SettingsPanel.GetCurrentCategory and SettingsPanel:GetCurrentCategory()
		local gold = mine and shown ~= nil and shown ~= line and menu.GuidePathChild(line, shown) ~= nil
		local r, g, b
		if gold then
			r, g, b = 1, 0.82, 0
		else
			local font = label.GetFontObject and label:GetFontObject()
			if font and font.GetTextColor then r, g, b = font:GetTextColor() end
			if type(r) ~= "number" or type(g) ~= "number" or type(b) ~= "number" then r, g, b = 1, 1, 1 end
		end
		-- (A line gold that neither we nor its font made gold: logged once, the
		-- line and the page shown, so a stuck line seen in play names its cause.)
		if not menu.tintOddLogged and button.cineLastGold == false and not IsGold(r, g, b) then
			local cr, cg, cb = label:GetTextColor()
			if IsGold(cr, cg, cb) and ns.Log then
				menu.tintOddLogged = true
				ns.Log("ui", ("left list: %s gold, not by us (page shown %s, font %s)"):format(
					tostring(line.GetName and line:GetName()), tostring(shown and shown.GetName and shown:GetName()),
					tostring(label.GetFontObject and label:GetFontObject() and label:GetFontObject().GetName
						and label:GetFontObject():GetName())))
			end
		end
		label:SetTextColor(r, g, b, 1)
		button.cineLastGold = gold and true or false
		button.cineTinted = mine or nil
	end
	-- The mark where the section you are in ends (2026-12-18, the user picked
	-- look A, only the one you're in, from Tools/left-list-section-end-mock.html;
	-- then "too long, disjointed", look E of left-list-section-end-mock2.html):
	-- a gold hairline under the LAST DRAWN line of the top group the page shown
	-- is in (the last child, or that child's last child while it's open), from
	-- that group's spine to just past its longest drawn name, fading right.
	-- menu.EndLineOf works out the line, the group and the depth once a paint;
	-- the paint loop finds the longest name; menu.PaintEnd draws it after.
	function menu.EndLineOf(shown, ours)
		local root = ns.settingsCategory
		if not (root and type(shown) == "table" and shown.GetParentCategory) then return nil end
		local group, each, hops = nil, shown, 0
		-- (Bounded: a category that answers itself as its parent, as the lab's stand-in
		-- window's does, looped here for ever, 2026-12-18.)
		while type(each) == "table" and each.GetParentCategory and hops < 12 do
			hops = hops + 1
			local up = each:GetParentCategory()
			if up == root then group = each break end
			if up == each then break end
			each = up
		end
		if not (group and ours[group]) then return nil end
		local node = group
		local moved, depth = false, 0
		while node.IsExpanded and node:IsExpanded() and node.GetSubcategories do
			local subs = node:GetSubcategories()
			local lastSub
			if type(subs) == "table" then
				for i = #subs, 1, -1 do
					if not subs[i].redirectCategory then lastSub = subs[i] break end
				end
			end
			if not lastSub then break end
			node, moved, depth = lastSub, true, depth + 1
		end
		if not moved then return nil end
		return node, group, depth
	end
	-- (Is category the group or under it.)
	function menu.UnderGroup(category, group)
		local each = category
		while type(each) == "table" do
			if each == group then return true end
			each = each.GetParentCategory and each:GetParentCategory()
		end
		return false
	end
	-- (Under the line, 1 below. When that line is the page shown, or the mouse is on
	-- it, the game draws its own bar ending at the line's bottom: the mark then sits
	-- ON that edge, above the bar, so the two meet and no second line shows: the
	-- user, 2026-12-18, "should overlap nicely", then a shot of the hovered line.)
	function menu.PlaceEnd(button)
		local tex = button.cineEnd
		if not (tex and button.cineEndX) then return end
		local height = button.GetHeight and button:GetHeight() or 20
		if height <= 0 then height = 20 end
		local thin = button.cineEndThin or 1
		local on = menu.endLine ~= nil and menu.endLine == menu.endShown
		if not on and button.IsMouseOver then on = button:IsMouseOver() and true or false end
		local drop = on and (height - thin) or (height + 1)
		tex:SetDrawLayer(on and "OVERLAY" or "ARTWORK", 7)
		tex:ClearAllPoints()
		tex:SetPoint("TOPLEFT", button, "TOPLEFT", button.cineEndX, -drop)
		tex:SetSize(button.cineEndLength, thin)
	end
	-- (right: the longest drawn name's right edge on screen, nil: a fixed length.)
	function menu.PaintEnd(button, on, right)
		local tex = button.cineEnd
		if not on then
			if tex then tex:Hide() end
			return
		end
		if not tex then
			tex = button:CreateTexture(nil, "ARTWORK")
			-- (As faint as the other guides, menu.GUIDE_DIM, flat: the user, 2026-12-18,
			-- "i need it as faint as the other lines"; it fades no more, it is short now.)
			tex:SetColorTexture(1, 0.82, 0, 1)
			tex:SetAlpha(menu.GUIDE_DIM)
			button.cineEnd = tex
		end
		local thin = 1
		local PixelUtil = _G.PixelUtil
		if PixelUtil and PixelUtil.GetPixelToUIUnitFactor and button.GetEffectiveScale then
			local scale = button:GetEffectiveScale()
			if scale and scale > 0 then thin = math.max(1, PixelUtil.GetPixelToUIUnitFactor() / scale) end
		end
		-- (From the group's spine: 10 in per level the line is under it, the guides' x.)
		local x = 20 - 10 * (menu.endDepth or 1)
		local length = 76
		local left = button.GetLeft and button:GetLeft()
		if right and left then length = math.max(30, right - left + 6 - x) end
		button.cineEndX, button.cineEndLength, button.cineEndThin = x, length, thin
		menu.PlaceEnd(button)
		tex:Show()
	end
	-- ours: the categories that are ours; shown: the page shown's category.
	-- category: this line's if it's ours (else its guides go).
	function menu.PaintGuides(button, category, ours, shown)
		if category ~= nil and category == menu.endLine then
			menu.endButton = button
		else
			menu.PaintEnd(button, false)
		end
		local n, elbow = 0, false
		if category then
			local height = button.GetHeight and button:GetHeight() or 20
			if height <= 0 then height = 20 end
			local mid = math.floor(height / 2)
			local child, up, level = category, category.GetParentCategory and category:GetParentCategory(), 1
			while up and ours[up] do
				local at, count = menu.GuideIndex(up, child)
				local pathAt = menu.GuideIndex(up, menu.GuidePathChild(up, shown))
				local x = 20 - 10 * level
				if at then
					local last = at == count
					if level == 1 then
						-- (Its parent's line: down to this line's middle, on if more
						-- follow, then a rounded turn (ListElbow, 2026-12-06, the user's
						-- Discord thread lines) into a tick to its label. A line with
						-- its own open arrow: a short square tick to it, no room to turn.)
						local open = button.cineArrow and button.cineArrow:IsShown()
						local turn = not open and menu.ELBOW_SIZE or 0
						n = n + 1
						menu.GuideBar(button, n, x, -1, x + 1, mid + 1 - turn, pathAt and at <= pathAt)
						if not last then
							n = n + 1
							menu.GuideBar(button, n, x, mid + 1 - turn, x + 1, height + 1, pathAt and at < pathAt)
						end
						if turn > 0 then
							elbow = true
							menu.GuideElbow(button, x, mid + 1 - turn, turn, pathAt == at)
						end
						n = n + 1
						menu.GuideBar(button, n, x + (turn > 0 and turn or 1), mid, open and 13 or 32, mid + 1, pathAt == at)
					elseif not last then
						-- (A line further up passing by: straight through.)
						n = n + 1
						menu.GuideBar(button, n, x, -1, x + 1, height + 1, pathAt and at < pathAt)
					end
				end
				child, up, level = up, up.GetParentCategory and up:GetParentCategory(), level + 1
			end
			-- (Its own line down from its open arrow, to the lines under it.)
			if button.cineArrow and button.cineArrow:IsShown() then
				n = n + 1
				menu.GuideBar(button, n, 20, mid + 6, 21, height + 1, menu.GuidePathChild(category, shown) ~= nil)
			end
		end
		-- (Lit path: its label gold while the page shown is under it, GuideTint.)
		menu.GuideTint(button)
		local pool = button.cineGuides
		if pool then
			for i = n + 1, #pool do pool[i]:Hide() end
		end
		if not elbow and button.cineElbow then button.cineElbow:Hide() end
	end
	function menu.PlatesLineClick(button)
		local data = button:GetElementData()
		local line = type(data) == "table" and data.data
		if type(line) == "table" then ns.PlatesPageClick(line.category) end
	end
	-- (The lines with a line drawn under them: what shows, whatever a flag says.
	-- One table, kept and wiped.)
	menu.drawnUnder = {}
	function menu.SeeDrawn(data)
		local inner = type(data) == "table" and data.data
		local category = type(inner) == "table" and inner.category
		local parent = category and category.GetParentCategory and category:GetParentCategory()
		if parent then menu.drawnUnder[parent] = true end
	end
	-- settle: from the look every 0.15 s, not from inside a click, where the
	-- game has flagged a line open and not made its list yet.
	-- Cost, gamepad UI on: one more walk of the list's lines a look, no garbage.
	function menu.PaintArrows(settle)
		local list = SettingsPanel and SettingsPanel.GetCategoryList and SettingsPanel:GetCategoryList()
		local box = list and list.ScrollBox
		if not (box and box.ForEachFrame) then
			if not arrowLogged and ns.Log and SettingsPanel and SettingsPanel:IsVisible() then
				arrowLogged = true
				local keys = {}
				for k in pairs(list or {}) do if type(k) == "string" and #keys < 30 then keys[#keys + 1] = k end end
				ns.Log("ui", ("left list arrows: no ScrollBox.ForEachFrame (list %s; its keys: %s)")
					:format(tostring(list ~= nil), table.concat(keys, ",")))
			end
			return
		end
		local ours = {}
		for _, category in pairs(subpages) do
			if type(category) == "table" then ours[category] = true end
		end
		menu.ours = ours
		local seen, mine, toggles = 0, 0, 0
		local shown = SettingsPanel.GetCurrentCategory and SettingsPanel:GetCurrentCategory() or nil
		menu.endLine, menu.endGroup, menu.endDepth = menu.EndLineOf(shown, ours)
		menu.endShown = shown
		menu.endButton, menu.endRight = nil, nil
		local padOn = ns.GamepadUIOn()
		if padOn then
			wipe(menu.drawnUnder)
			local provider = box.GetDataProvider and box:GetDataProvider()
			if provider then provider:ForEach(menu.SeeDrawn) else padOn = false end
		end
		box:ForEachFrame(function(button)
			seen = seen + 1
			local category = CategoryOf(button, ours)
			local toggle = ToggleOf(button)
			local isOurs = category ~= nil
			if toggle then toggles = toggles + 1 end
			-- (The line itself: folded before the game's click, menu.FoldBeforeClick.
			-- The list's lines are shared, so whose line it is is looked up per click.)
			-- (Cinematic's own top line too, 2026-12-08: clicked, its groups never
			-- folded, since Fold after the game's click changes flags only. Looked
			-- at only till a line is hooked: no table made.)
			local root = ns.settingsCategory
			local isRoot = false
			if not isOurs and not button.cineFoldHooked and root ~= nil and button.GetElementData then
				local data = button:GetElementData()
				isRoot = type(data) == "table" and type(data.data) == "table" and data.data.category == root
			end
			-- (Any line may be the game's Nameplates page's, the lines being shared:
			-- yours in place of CineMode's values before that page is drawn,
			-- Core.lua's ns.PlatesPageClick. Hooked once a line.)
			-- (The list's headers and gaps aren't buttons: no PreClick to hook.)
			if not button.cinePlatesHooked and button.GetElementData and button:HasScript("PreClick") then
				button.cinePlatesHooked = true
				button:HookScript("PreClick", menu.PlatesLineClick)
			end
			if (isOurs or isRoot) and not button.cineFoldHooked then
				button.cineFoldHooked = true
				-- (The controller's A: aimed as its cursor enters, given back as it leaves.)
				button:HookScript("OnEnter", menu.pad.Enter)
				button:HookScript("OnLeave", menu.pad.Release)
				button:HookScript("PreClick", function(self)
					local live = {}
					for _, each in pairs(subpages) do
						if type(each) == "table" then live[each] = true end
					end
					if ns.settingsCategory then live[ns.settingsCategory] = true end
					local picked = CategoryOf(self, live)
					if picked then pcall(menu.FoldBeforeClick, picked) end
					menu.lineClicked = picked
				end)
				-- (After the game's click: the line's own page picked again, even
				-- with the line picked already, menu.OpenLineDefault. PostClick, not
				-- OnClick: the list sets each button's OnClick again as it lays its
				-- lines out (Blizzard_CategoryList.lua's Initializer), so a hook on
				-- it was gone by the next click (run q4b73); PostClick it never sets.)
				button:HookScript("PostClick", function()
					local picked = menu.lineClicked
					menu.lineClicked = nil
					-- (ns.testNoLinePage: Tools/offline/listclick.lua's control, the old way.)
					if picked and menu.OpenLineDefault and not ns.testNoLinePage then
						local ok, err = pcall(menu.OpenLineDefault, picked)
						if not ok and ns.Log then ns.Log("error", "left list line page: " .. tostring(err)) end
					end
				end)
			end
			if isOurs and toggle and toggle:IsShown() then
				mine = mine + 1
				if not button.cineArrow then
					button.cineArrow = button:CreateTexture(nil, "OVERLAY")
					button.cineArrow:SetSize(16, 16)
					button.cineArrow:SetTexture(ARROW)
				end
				button.cineArrow:ClearAllPoints()
				button.cineArrow:SetPoint("CENTER", toggle, "CENTER", 0, 0)
				-- (Only an open line shows its arrow, pointing down; a folded one
				-- none, its +/- still there to click, unseen: the user,
				-- 2026-12-06, "hide the > unless one is expanded". With the gamepad
				-- UI on a folded one shows it pointing right, 2026-12-19, "Mouse,
				-- add the ►": a mouse press there picks the line before the click,
				-- so the line itself opens nothing.)
				local open = category.IsExpanded and category:IsExpanded() or category.expanded
				if padOn and open and not menu.drawnUnder[category] then
					-- (Flagged open with nothing under it: the arrow's first click
					-- would only close it, run qea2d.)
					if settle and not InCombatLockdown() and category.SetExpanded then
						category:SetExpanded(false)
						ns.padOpenCleared = (ns.padOpenCleared or 0) + 1 -- (for the test)
					end
					open = false
				end
				button.cineArrow:SetRotation(open and -math.pi / 2 or 0)
				button.cineArrow:SetShown((open or padOn) and true or false)
				toggle:SetAlpha(0)
				button.cineToggle = toggle
				-- (Painted again the moment it's clicked: the list made again
				-- under it, the game's +/- would show till the next look.)
				if not toggle.cineHooked then
					toggle.cineHooked = true
					toggle:HookScript("OnClick", function() menu.PaintSoon() end)
				end
			else
				if button.cineArrow then button.cineArrow:Hide() end
				if button.cineToggle then
					button.cineToggle:SetAlpha(1)
					button.cineToggle = nil
				end
			end
			-- (Guides and the lit path, after the arrow: the tick stops at it.)
			menu.PaintGuides(button, category, ours, shown)
			-- (The longest name drawn under the section's group: its right edge, for the end mark.)
			if category and menu.endGroup and category ~= menu.endGroup and button.Label
				and button.Label.GetStringWidth and menu.UnderGroup(category, menu.endGroup) then
				local labelLeft = button.Label.GetLeft and button.Label:GetLeft()
				if labelLeft then
					local edge = labelLeft + button.Label:GetStringWidth()
					if not menu.endRight or edge > menu.endRight then menu.endRight = edge end
				end
			end
			-- (The game sets the label's font again on hover, as it's picked and as
			-- the line is reused (UpdateStateInternal, Blizzard_CategoryList.lua),
			-- but on Forever that leaves our color as it was (rule
			-- forever.fontstring.setfontobject-keeps-textcolor, run qa32c): its
			-- color set again right after, every time. Hover hooks as well,
			-- for a client whose line has no UpdateStateInternal.)
			if not button.cineTintHooked then
				button.cineTintHooked = true
				if type(button.UpdateStateInternal) == "function" then
					hooksecurefunc(button, "UpdateStateInternal", menu.GuideTint)
				elseif button.HookScript then
					button:HookScript("OnEnter", menu.GuideTint)
					button:HookScript("OnLeave", menu.GuideTint)
				end
			end
		end)
		-- (The end mark, now the longest name is known; the other lines hid theirs.)
		if menu.endButton then menu.PaintEnd(menu.endButton, true, menu.endRight) end
		-- (Logged once it's found ours, or what a line holds if it can't.)
		if (not arrowLogged or (mine > 0 and not menu.arrowFound)) and ns.Log and seen > 0 then
			arrowLogged = true
			menu.arrowFound = mine > 0
			-- (And the parts of the first line with children of its own, to see
			-- where its +/- is if none was found: each child and region.)
			local parts = {}
			box:ForEachFrame(function(button)
				if #parts > 0 then return end
				local category, data = CategoryOf(button, ours)
				-- (Its element data's keys, a level down: where the category is.)
				if type(data) == "table" then
					local keys = {}
					for k, v in pairs(data) do
						keys[#keys + 1] = tostring(k) .. ":" .. type(v)
						if type(v) == "table" then
							for k2, v2 in pairs(v) do
								if #keys < 40 then keys[#keys + 1] = tostring(k) .. "." .. tostring(k2) .. ":" .. type(v2) end
							end
						end
					end
					parts[#parts + 1] = "data {" .. table.concat(keys, ",") .. "}"
				else
					parts[#parts + 1] = "data " .. type(data)
				end
				for k, v in pairs(button) do
					if type(k) == "string" and type(v) == "table" and v.GetObjectType then
						local ok, kind = pcall(v.GetObjectType, v)
						local w = v.GetWidth and v:GetWidth() or 0
						local tex = v.GetTexture and v:GetTexture()
						local atlas = v.GetAtlas and v:GetAtlas()
						parts[#parts + 1] = ("%s=%s %dpx %s"):format(k, ok and kind or "?", w, tostring(atlas or tex))
					end
				end
				parts[#parts + 1] = "category " .. tostring(category and (category.GetName and category:GetName() or category.name))
			end)
			ns.Log("ui", ("left list arrows: %d lines, %d with a toggle, %d of ours with one; a line's parts: %s")
				:format(seen, toggles, mine, table.concat(parts, "; ")))
		end
	end
	-- Painted now and again as the list settles (it lays out its lines as the
	-- frame ends), so the game's +/- never shows on ours.
	function menu.PaintSoon()
		pcall(menu.PaintArrows)
		C_Timer.After(0, function() pcall(menu.PaintArrows) end)
	end
	-- The controller's A opens a closed line of ours (2026-12-19, the user:
	-- "pressing A expands the selected row"). The game's A on a line only picks
	-- its page. While the controller's cursor is on a line of ours with an arrow
	-- and nothing drawn under it, A is bound over the game's to a secure button
	-- that clicks that arrow, so the game's own code opens it and makes the list
	-- (ours never does: blocked in fights). Any other time A is the game's. Out
	-- of fights only. Tools/tests/gamepad-left-list-fold.md, run qea2d.
	menu.pad = {}
	function menu.pad.Release()
		local pad = menu.pad
		if pad.bound and not InCombatLockdown() then
			ClearOverrideBindings(pad.owner)
			pad.bound = nil
		end
	end
	-- (Is a line under pad.asked in the list: what shows, whatever its flag says.)
	function menu.pad.Look(data)
		local inner = type(data) == "table" and data.data
		local category = type(inner) == "table" and inner.category
		if category and category.GetParentCategory and category:GetParentCategory() == menu.pad.asked then
			menu.pad.drawn = true
		end
	end
	function menu.pad.Make()
		local pad = menu.pad
		local owner = CreateFrame("Frame", nil, SettingsPanel)
		owner:SetScript("OnHide", pad.Release)
		-- (Fires before the lockdown: the game's A is back for the whole fight.)
		owner:RegisterEvent("PLAYER_REGEN_DISABLED")
		owner:SetScript("OnEvent", pad.Release)
		local button = CreateFrame("Button", "CinematicPadOpen", UIParent, "SecureActionButtonTemplate")
		button:SetAttribute("type", "click")
		button:SetAttribute("useOnKeyDown", true)
		button:RegisterForClicks("AnyDown")
		pad.owner, pad.button = owner, button
	end
	-- settle: true from the look every 0.15 s, false from the cursor entering a
	-- line (inside the game's pick, before it has made its list).
	-- Cost: the cursor's frame read; on a closed line of ours, one walk of the
	-- list's lines. No garbage.
	function menu.pad.Aim(settle)
		local pad = menu.pad
		if InCombatLockdown() then return end
		local nav, panel = _G.SmartNavigation, SettingsPanel
		if not (ns.GamepadUIOn() and nav and nav.GetCurrentButton and panel and panel:IsShown()) then
			return pad.Release()
		end
		local line, onArrow = nav:GetCurrentButton(), false
		local parent = line and line.GetParent and line:GetParent()
		if parent and parent.Toggle == line then line, onArrow = parent, true end
		local category = line and line.GetElementData and LineCategory(line)
		if not (category and line.Toggle and line.Toggle:IsShown() and menu.ours
			and (menu.ours[category] or category == ns.settingsCategory)) then
			return pad.Release()
		end
		local list = panel.GetCategoryList and panel:GetCategoryList()
		local provider = list and list.ScrollBox and list.ScrollBox:GetDataProvider()
		if not provider then return pad.Release() end
		pad.asked, pad.drawn = category, false
		provider:ForEach(pad.Look)
		if pad.drawn then return pad.Release() end
		-- (Marked open with nothing under it, left by our fold as the line was
		-- picked: the arrow would only close it, so A took two presses, run qea2d.)
		if settle and category.IsExpanded and category:IsExpanded() then
			category:SetExpanded(false)
			ns.padOpenCleared = (ns.padOpenCleared or 0) + 1 -- (for the test)
		end
		-- (On the arrow itself the game's A clicks it already.)
		if onArrow then return pad.Release() end
		if pad.bound == line.Toggle then return end
		if not pad.button then pad.Make() end
		pad.button:SetAttribute("clickbutton", line.Toggle)
		ClearOverrideBindings(pad.owner)
		SetOverrideBindingClick(pad.owner, true, _G.GAMEPAD_FACE_BOTTOM or "PAD1", "CinematicPadOpen", "LeftButton")
		pad.bound = line.Toggle
	end
	function ns.TestPadAim(settle) menu.pad.Aim(settle) end -- (listclick.lua)
	function ns.TestPaintArrows(settle) menu.PaintArrows(settle) end
	function menu.pad.Enter()
		local ok, err = pcall(menu.pad.Aim, false)
		if not ok and ns.Log then ns.Log("error", "left list gamepad A: " .. tostring(err)) end
	end
	function menu.AutoFold()
		-- (The list made again: painted at once, not at the next look.)
		local list = SettingsPanel and SettingsPanel.GetCategoryList and SettingsPanel:GetCategoryList()
		if list and list.CreateCategories and not menu.listHooked then
			menu.listHooked = true
			hooksecurefunc(list, "CreateCategories", function() menu.PaintSoon() end)
		end
		-- (The arrows: painted while the settings show.)
		if SettingsPanel and not menu.arrowWatch then
			local watch = CreateFrame("Frame", nil, SettingsPanel)
			local wait = 0
			ns.SetOnUpdate(watch, function(_, elapsed)
				wait = wait - elapsed
				if wait > 0 then return end
				wait = 0.15
				local ok, err = pcall(menu.PaintArrows, true)
				if ok then ok, err = pcall(menu.pad.Aim, true) end
				if not ok and not menu.arrowError then
					menu.arrowError = true
					if ns.Log then ns.Log("error", "left list arrows: " .. tostring(err)) end
				end
			end)
			menu.arrowWatch = watch
		end
		local EventRegistry = _G.EventRegistry
		if not (EventRegistry and EventRegistry.RegisterCallback) then return end
		EventRegistry:RegisterCallback("Settings.CategoryChanged", function(_, category)
			local ok, err = pcall(Fold, category)
			if not ok and ns.Log then ns.Log("error", "left list fold: " .. tostring(err)) end
			-- (The lit path moves with the page shown: painted now, not at the next look.)
			menu.PaintSoon()
		end, menu)
	end
end

-- A page's top line (2026-12-05, the user's "clean top row", the Design
-- mock's Clean board): at the left, a hub's path (Cinematic > Interface >
-- Chat: each step a link, the hub's to its main page, the page shown
-- in white, its favorite star after it); at the right three dots, the page
-- menu (Search this page, Add to or Remove from Favorites, Reset page, a
-- part's Unload), the search box left of them while open. The old Reset page button
-- stays made, never shown (its click still the reset: the tests'). Made once
-- a page or hub; menu.MakePageBar(parent, box, opts) gives the bar (bar:Paint()
-- as the page shown changes). opts: anchor { point, relativeTo, relativePoint,
-- x, y } for "...", reset() the content Reset page puts back (nil: none
-- there), path() the steps ({ text, open = page, hub = hub, here = true }).
-- (Fields on menu, not locals: the file's main chunk is near Lua's 200.)
-- A page's title line taken into its top line (2026-12-05, the user: "feels
-- like we can get rid of the header?"): the title hidden, the path's last step
-- names the page; what sat right of the title (its "?", On/Off switch, Style
-- link, palette, Load box...) goes after that step, and what hung under the
-- title hangs under a spacer in its place: on a hub page 1 px tall (what's
-- under moves up), on a page in no hub the title's own height (its top line
-- is where the title was). holder: a hub's frame (the path isn't in the
-- page's scroll frame): what moves goes in a frame there, shown with the page.
-- Gives the line, or nil (no title, or a page under tabs: none to take).
function menu.SideBySide(point, rel)
	return (point == "LEFT" or point == "RIGHT" or point == "CENTER")
		and (rel == "LEFT" or rel == "RIGHT" or rel == "CENTER")
end
function menu.LiftTitleLine(content, holder, lineY)
	local line = content.titleLine
	if line == false then return nil end
	local title = content.pageTitle
	if not line then
		if not title or not title.GetPoint or not title:GetPoint(1) then return nil end -- (not made yet)
		if title.dropped or content.tabbedPage then
			content.titleLine = false
			return nil
		end
		-- (On a hub page up by most of the room above the title too: the hub's
		-- top line has room under it already (HUD General's tabs sat ~70 px
		-- under the path, run q9e7d's shot). 24 since 2026-12-06, the user on
		-- Interface General's gap over Combat: "that the best we can close it?",
		-- then "all hub pages": 12 left ~25 px empty over every hub page's first row.)
		local spacer, up = CreateFrame("Frame", nil, content), holder and 24 or 0
		for i = 1, ns.NumPoints(title) do
			local point, rel, relPoint, x, y = title:GetPoint(i)
			spacer:SetPoint(point, rel, relPoint, x, (y or 0) + up)
		end
		spacer:SetSize(math.max(1, title:GetStringWidth() or 1), holder and 1 or math.max(1, title:GetHeight() or 1))
		-- (y0: where the title was. What's on its line is level with it, or,
		-- moved, with the path: a HUD section's palette, its switch tied to a
		-- part of the line but down by its heading, is neither (run q504e).)
		local _, y0 = title:GetCenter()
		line = { content = content, title = title, spacer = spacer, members = {}, direct = {}, scans = 0, y0 = y0, homes = {} }
		if holder then
			local box = CreateFrame("Frame", nil, holder)
			box:SetAllPoints(holder)
			box:SetFrameLevel(holder:GetFrameLevel() + 8)
			box:SetShown(content:IsVisible())
			content:HookScript("OnShow", function() box:Show() end)
			content:HookScript("OnHide", function() box:Hide() end)
			line.holder = box
		end
		title:Hide()
		-- (kept hidden: a page that shows its title again (Camera Settings, run q504e))
		title.Show = title.Hide
		title.SetShown = title.Hide
		title.lifted = true -- (the tests')
		content.titleLine = line
		if content.onTitleLifted then content.onTitleLifted() end
	end
	-- (Twice: as the page first shows, and a frame later, for what's made
	-- then (a palette by the switch, the Load box). Not after: per page, once.)
	if line.scans >= 2 then return line end
	line.scans = line.scans + 1
	local found, list = true, {}
	for _, child in ipairs({ content:GetChildren() }) do
		list[#list + 1] = child
		for _, inner in ipairs({ child:GetChildren() }) do list[#list + 1] = inner end
	end
	for _, region in ipairs({ content:GetRegions() }) do list[#list + 1] = region end
	local members, done = line.members, {}
	while found do
		found = false
		for _, object in ipairs(list) do
			if not done[object] and not members[object] and object ~= title and object ~= line.spacer then
				local points, toTitle, beside, under = {}, false, false, false
				for i = 1, ns.NumPoints(object) do
					local point, rel, relPoint, x, y = object:GetPoint(i)
					points[i] = { point, rel, relPoint, x, y }
					if rel == title then
						toTitle = true
						if menu.SideBySide(point, relPoint) then beside = true else under = true end
					elseif rel and members[rel] and menu.SideBySide(point, relPoint) then
						beside = true
					end
				end
				if beside and line.y0 then
					local _, y = object:GetCenter()
					if y and math.abs(y - line.y0) > 14 and not (lineY and math.abs(y - lineY) <= 14) then
						beside, under = false, false
					end
				end
				if beside then
					members[object] = true
					done[object] = true
					found = true
					if toTitle then line.direct[#line.direct + 1] = { object = object, points = points } end
					if line.holder and not members[object:GetParent()] and object.SetParent then
						line.homes[object] = object:GetParent()
						object:SetParent(line.holder)
					end
				elseif under then
					done[object] = true
					object:ClearAllPoints()
					for _, each in ipairs(points) do
						object:SetPoint(each[1], each[2] == title and line.spacer or each[2], each[3], each[4], each[5])
					end
				end
			end
		end
	end
	return line
end
-- The line's parts that sat right of the title: right of target now.
-- A part of the line its page puts elsewhere for a while (the HUD page's "?"
-- by a section's heading): back in the page, its scroll frame's, till the
-- line's placed again (menu.TitleLineBack).
function menu.TitleLineLeave(content, object)
	local line = content.titleLine
	if not (line and line.members[object]) then return end
	object.titleLineOut = true
	if line.homes[object] then object:SetParent(line.homes[object]) end
end
-- The line placed again (its top line's star and all); false: no line.
function menu.TitleLineBack(content)
	local line = content.titleLine
	if not (line and line.Place) then return false end
	line.Place()
	return true
end
-- stop: what text on it stays left of (the dots): one line, cut
-- short (Camera's Load note ran under it, run q504e).
function menu.PlaceTitleLine(line, target, stop)
	for _, each in ipairs(line.direct) do
		local object = each.object
		-- (A HUD section up: its "?" stays by the section's heading. Placed again
		-- a moment after Layout it came back up here, on the On/Off switch:
		-- Party & Raid > Raid, 2026-12-11.)
		if not (object.titleLineOut and line.content.headerSwitchOff) then
			if object.titleLineOut then -- (back from where its page put it: menu.TitleLineLeave)
				object.titleLineOut = nil
				if line.homes[object] then object:SetParent(line.holder) end
			end
			object:ClearAllPoints()
			for _, point in ipairs(each.points) do
				object:SetPoint(point[1], point[2] == line.title and target or point[2], point[3], point[4], point[5])
			end
		end
	end
	local edge = stop and stop:GetLeft()
	if not edge then return end
	for object in pairs(line.members) do
		if object:IsObjectType("FontString") and object:IsShown() then
			local left = object:GetLeft()
			if left and left + object:GetWidth() > edge - 8 then
				object:SetWordWrap(false)
				object:SetWidth(math.max(20, edge - 8 - left))
			end
		end
	end
end

function menu.MakePageBar(parent, box, opts)
	local bar = { parent = parent, box = box, opts = opts, crumbs = {} }
	local GOLD, WHITE, DIM = { 1, 0.82, 0 }, { 1, 1, 1 }, { 0.55, 0.55, 0.55 }
	-- (The page menu: three quiet dots, the only button at the top right of every page since 2026-12-26, the user:
	-- "can we cleanup our topright buttons", "dots only". The search icon, a part's Unload button and the Cinematic
	-- page's "Reset..." before are entries of its menu. opts.moreParent: the frame it's on, if not the bar's.)
	local more = CreateFrame("Button", nil, opts.moreParent or parent)
	more:SetPoint(unpack(opts.anchor))
	more:SetSize(28, 22)
	more.searchSkip = true
	Tooltip(more, opts.moreTip or L["Search this page, add it to your favorites, or reset it."])
	do
		local dots = {}
		for i = 1, 3 do
			local dot = more:CreateTexture(nil, "ARTWORK")
			dot:SetTexture(ns.TEXTURES .. "SmallDot")
			dot:SetSize(4, 4)
			dot:SetPoint("CENTER", (i - 2) * 7, 0)
			dots[i] = dot
		end
		-- (The rounded back made at the first hover. Cost: a hover, a few colors.)
		local CLEAR, OVER = { 0, 0, 0, 0 }, { 1, 1, 1, 0.08 }
		local function Paint(over)
			for _, dot in ipairs(dots) do
				if over then dot:SetVertexColor(1, 0.82, 0) else dot:SetVertexColor(0.79, 0.73, 0.42) end
			end
			if ns.RoundBox and (over or more.painted) then
				more.painted = true
				ns.RoundBox(more, over and OVER or CLEAR, over and OVER or CLEAR, 6)
			end
		end
		Paint(false)
		more:HookScript("OnEnter", function() Paint(true) end)
		more:HookScript("OnLeave", function() Paint(false) end)
		more:HookScript("OnHide", function() Paint(false) end)
	end
	bar.more = more
	-- The named page's On/Off switch, right of its name, on every page that has
	-- one (2026-12-11, the user: "some pages have this green on off switch and
	-- some dont. it seems sporadic"): a page with no tabs has its own there
	-- (MakeHeaderSwitch, menu.LiftTitleLine); this one stands in on a page under
	-- tabs (ns.DropPageHeader drops theirs) and on the HUD page's sections. The
	-- same switch on all of a page's tabs: the one the path names, not the tab's
	-- (a right-click on a tab still flips that tab's). Made once a hub, the first
	-- time it's needed; painted as the page shown or a setting changes, nothing
	-- per frame. opts.switchPage(): the page the path names.
	-- (Right of the star while it's a favorite. Away while the open search box
	-- needs its room.)
	local function PaintSwitch()
		local name = opts.switchPage and opts.switchPage()
		local content = opts.content and opts.content()
		local last = bar.pageText
		local on, held, why
		if name and last and content and (content.tabbedPage or content.headerSwitchOff) and ns.GetDB() then
			on, held, why = menu.PageSwitchState(name)
		end
		local toggle = bar.switch
		-- (content.switchMark: a small mark the page keeps right of its switch, Combat Text's skull.)
		local mark = content and content.switchMark
		if bar.mark and bar.mark ~= mark then bar.mark:Hide() end
		bar.mark = mark
		if mark then mark:Hide() end
		if on == nil then
			if toggle then toggle:Hide() end
			return
		end
		if not toggle then
			toggle = CreateFrame("Button", nil, parent)
			toggle.searchSkip = true
			ns.MakeSwitchLook(toggle)
			toggle:SetScript("OnEnter", function(self)
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				GameTooltip:SetText(ns.PageLabel(self.page) or "", 1, 0.82, 0)
				GameTooltip:AddLine(self.why or L["Turns this page on or off, all its tabs with it."], 1, 1, 1, true)
				GameTooltip:Show()
			end)
			toggle:SetScript("OnLeave", function() GameTooltip:Hide() end)
			toggle:SetScript("OnClick", function(self)
				if self.why then return end -- (off with the one it's under: its tip says which)
				ns.FlipPageSwitch(self.page)
				ns.PaintPageSwitches()
			end)
			bar.switch = toggle
		end
		toggle.page, toggle.why = name, why
		ns.PaintSwitchLook(toggle, on and not held, held)
		local star = box.favoriteStar
		toggle:ClearAllPoints()
		toggle:SetPoint("LEFT", star and star.on and star or last, "RIGHT", 8, 0)
		toggle:Show()
		if box:IsShown() then
			local right, edge = toggle:GetRight(), (box.Left and box.Left.GetLeft and box.Left or box):GetLeft()
			if right and edge and right > edge - 4 then toggle:Hide() end
		end
		if mark then
			mark:SetParent(parent)
			mark:SetFrameLevel(toggle:GetFrameLevel())
			mark:ClearAllPoints()
			mark:SetPoint("LEFT", toggle, "RIGHT", 6, 0)
			mark:SetShown(toggle:IsShown() and not box:IsShown())
		end
	end
	bar.PaintSwitch = PaintSwitch
	-- (The star after the page's name (a hub's path) or left of the dots.)
	local function PlaceStar()
		local star = box.favoriteStar
		local last = bar.pageText
		local right = more -- (what the line stays left of)
		-- (The page's quiet ways to its look, content.looks: UI/ShowPages.lua's. Left of the dots, away while the search box is open.)
		local shown = opts.content and opts.content()
		local looks = shown and shown.looks
		if bar.looks ~= looks then
			for _, link in ipairs(bar.looks or {}) do link:Hide() end
			bar.looks = looks
		end
		for i, link in ipairs(looks or {}) do
			link:SetParent(parent)
			link:SetFrameLevel(more:GetFrameLevel())
			link:ClearAllPoints()
			link:SetPoint("RIGHT", right, "LEFT", i == 1 and -8 or -14, 0)
			link:SetShown(not box:IsShown() and not (ns.PageMade and not ns.PageMade(link.linkPage)))
			if link:IsShown() then right = link end
		end
		-- (No room for them all beside a long path, as in some languages: the outermost go, one by one.
		-- The left list has their pages too.)
		for i = #(looks or {}), 1, -1 do
			local link, from = looks[i], last and last:IsShown() and last:GetRight()
			local to = from and link:IsShown() and link:GetLeft()
			if to and to < from + 12 then
				link:Hide()
				right = i > 1 and looks[i - 1]:IsShown() and looks[i - 1] or more
			end
		end
		-- (The page's title line after the star while it's a favorite, else
		-- after the page's step.)
		if bar.line and last then
			bar.line.Place = PlaceStar
			menu.PlaceTitleLine(bar.line, star and star.on and star or last, box:IsShown() and box or right)
		end
		if not star then return PaintSwitch() end
		star:ClearAllPoints()
		if last and last:IsShown() then
			star:SetPoint("LEFT", last, "RIGHT", 4, 0)
			star.placedBy = last -- (the tests')
		else
			local edge = box:IsShown() and (box.Left and box.Left.GetLeft and box.Left or box) or right
			star:SetPoint("RIGHT", edge, "LEFT", -6, 0)
			star.placedBy = edge
		end
		PaintSwitch() -- (after the star: it goes right of it)
	end
	bar.PlaceStar = PlaceStar
	-- The search box: left of the dots while open ("Search this page" in their menu); shut again as it loses
	-- focus empty (Escape empties it). opts.open: always open, the Cinematic page's (the user, 2026-12-17).
	box:ClearAllPoints()
	box:SetPoint("RIGHT", more, "LEFT", -8, 0)
	box:SetShown(opts.open or false)
	function bar.OpenSearch()
		box:Show()
		box:SetFocus()
		PlaceStar()
	end
	function bar.ShutSearch()
		box:ClearFocus()
		if opts.open then return end
		box:Hide()
		PlaceStar()
	end
	if opts.open then PlaceStar() end
	box:HookScript("OnEditFocusLost", function(self)
		if (self:GetText() or "") == "" then bar.ShutSearch() end
	end)
	-- The page menu's entries ({ text, fn, red; line: a divider over it; part: a part's Unload }): the tests' too.
	-- Cost: a click.
	function bar.MenuItems()
		local items = {}
		if not opts.open then items[1] = { L["Search this page"], bar.OpenSearch } end
		local here = ns.FavoriteHere and ns.FavoriteHere()
		if here and ns.SetFavorite then
			local on = ns.IsFavorite(here)
			items[#items + 1] = { on and L["Remove from Favorites"] or L["Add to Favorites"],
				function() ns.SetFavorite(here, not on); PlaceStar() end }
		end
		-- (Your favorites, a submenu: one picked opens there; Edit favorites, the
		-- Cinematic page's Favorites tab. Only with one: 2026-12-05, the
		-- user's "1 + 2". Made as the menu opens: a click, no table kept.)
		if ns.HasFavorites and ns.HasFavorites() then
			local sub = {}
			for _, place in ipairs(ns.Favorites()) do
				sub[#sub + 1] = { ns.FavoriteName(place), function() ns.OpenFavorite(place) end }
			end
			sub[#sub + 1] = { L["Edit favorites..."], function() ns.OpenOptions("Favorites") end, dim = true }
			items[#items + 1] = { L["Favorites"], nil, sub = sub }
		end
		local content = opts.reset and opts.reset()
		if content then
			-- (No "..." on the menu's entries since 2026-12-10, the user: "we
			-- dont need the ... in the dropdown options".)
			items[#items + 1] = { L["Reset page"], function()
				ns.ShowPopup("CINEMATIC_RESET_PAGE", nil, nil, content)
			end, red = true, line = #items > 0 }
		end
		-- (A part's General page: ns.LoadPartButton.)
		local shown = opts.content and opts.content()
		local part = shown and shown.loadPart
		if part then
			items[#items + 1] = { ns.LoadWords(part, nil, true), function() ns.FlipLoadPart(part) end, part = part,
				line = not content and #items > 0 }
		end
		-- (The page's own: the Cinematic page's Reset addon.)
		for _, item in ipairs(opts.more and opts.more() or {}) do items[#items + 1] = item end
		return items
	end
	more:SetScript("OnClick", function(self)
		if box:HasFocus() then box:ClearFocus() end
		if not (MenuUtil and MenuUtil.CreateContextMenu) then -- (no menus: its first entry)
			for _, item in ipairs(bar.MenuItems()) do
				if item[2] then return item[2]() end -- (Favorites' submenu has none)
			end
			return
		end
		bar.menu = ns.ContextMenu(self, function(_, root) -- (kept: the tests' "opened")
			for _, item in ipairs(bar.MenuItems()) do
				if item.line then ns.MenuDivider(root) end
				local button = root:CreateButton(item.red and ("|cffff8080" .. item[1] .. "|r") or item[1], item[2])
				if button and button.SetResponse and MenuResponse then button:SetResponse(MenuResponse.Close) end
				-- (A submenu: Favorites' places.)
				for _, each in ipairs(item.sub or {}) do
					if each.dim then ns.MenuDivider(button) end
					local entry = button:CreateButton(each.dim and ("|cffaaaaaa" .. each[1] .. "|r") or each[1], each[2])
					if entry and entry.SetResponse and MenuResponse then entry:SetResponse(MenuResponse.Close) end
				end
			end
		end)
	end)
	-- A step of the path: a link (gold, white under the mouse), the page shown
	-- in white, plain dim. (The hub's had an arrow and its pages' list till
	-- 2026-12-26, the user: "just make them take you to the main page".)
	local function Crumb(i)
		local crumb = bar.crumbs[i]
		if crumb then return crumb end
		crumb = CreateFrame("Button", nil, parent)
		crumb.searchSkip = true
		crumb:SetHeight(18)
		crumb.text = crumb:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		crumb.text:SetPoint("LEFT")
		crumb.gap = parent:CreateFontString(nil, "OVERLAY", "GameFontDisable")
		crumb.gap:SetText(">")
		crumb:SetScript("OnEnter", function(self)
			if self.step and (self.step.open or self.step.hub) then self.text:SetTextColor(1, 1, 1) end
		end)
		crumb:SetScript("OnLeave", function(self)
			local c = self.color or GOLD
			self.text:SetTextColor(c[1], c[2], c[3])
		end)
		crumb:SetScript("OnClick", function(self)
			local step = self.step
			if not step then return end
			if step.hub then
				ns.OpenFirstTabs(step.hub.tiles[1]) -- (its main page, as its left list line)
			elseif step.back and ns.ShowHubTab then
				ns.ShowHubTab(step.back)
			elseif step.open ~= nil then
				ns.OpenOptions(step.open ~= "" and step.open or nil)
			end
		end)
		bar.crumbs[i] = crumb
		return crumb
	end
	-- Drawn again as the page shown changes (a hub's icon picked).
	function bar.Paint()
		local steps = opts.path and opts.path() or {}
		local x = 0
		bar.pageText = nil

		for i, step in ipairs(steps) do
			local crumb = Crumb(i)
			crumb.step = step
			crumb.text:SetText(step.text)
			local link = step.open ~= nil or step.hub ~= nil
			crumb.color = step.here and WHITE or link and GOLD or DIM
			crumb.text:SetTextColor(crumb.color[1], crumb.color[2], crumb.color[3])
			crumb:EnableMouse(link)
			local width = crumb.text:GetStringWidth()
			crumb:SetWidth(math.max(1, width))
			crumb:ClearAllPoints()
			crumb:SetPoint("LEFT", parent, "TOPLEFT", opts.left + x, opts.top)
			crumb:Show()
			x = x + width
			if steps[i + 1] then
				crumb.gap:ClearAllPoints()
				crumb.gap:SetPoint("LEFT", parent, "TOPLEFT", opts.left + x + 6, opts.top)
				crumb.gap:Show()
				x = x + 6 + crumb.gap:GetStringWidth() + 6
			else
				crumb.gap:Hide()
			end
			if step.here then bar.pageText = crumb.text end
		end
		for i = #steps + 1, #bar.crumbs do
			bar.crumbs[i]:Hide()
			bar.crumbs[i].gap:Hide()
		end
		-- (The page's title line into it: menu.LiftTitleLine.)
		local content = opts.content and opts.content()
		local lineY = bar.pageText and select(2, bar.pageText:GetCenter())
		bar.line = content and menu.LiftTitleLine(content, opts.holder and parent or nil, lineY)
		if bar.line and bar.line.scans < 2 then
			C_Timer.After(0, function()
				if not (opts.content and opts.content() == content) then return end
				bar.line = menu.LiftTitleLine(content, opts.holder and parent or nil, lineY)
				PlaceStar()
			end)
		end
		PlaceStar()
	end
	PlaceStar()
	local star = box.favoriteStar
	if star then star:HookScript("OnClick", function() C_Timer.After(0, PlaceStar) end) end -- (taken off: the line back)
	return bar
end

-- Hubs: a sub-page holding several pages, picked from a row of icons at its
-- top (the page shows under them, its name on the icon's mouseover). Above
-- the icons, a search box for all its pages and Reset page for the one shown.
-- (Since 2026-12-05 the icons aren't shown (HUB_ICON_ROW): the hub's top line
-- (menu.MakePageBar) has its path, the hub's step a list of its pages, and
-- the left list has a line each. The icons stay made: their switches,
-- favorites and tours go by them.)
-- HubAdd(canvas, name, searchPage) takes a page into its hub (false: in none);
-- HubTab(name) shows a page in its hub and gives the hub's name (false: in none).
-- A band's shown name: its id (section = "...") kept for saves, links and
-- checks (page-ids-vs-labels). (Camera's "Cameras" shows "Auto Cams",
-- 2026-12-06, the user: Camera > Cameras was too confusing.)
do
	local BAND_LABELS = { Cameras = "Auto Cams" }
	function ns.BandLabel(band)
		return L[BAND_LABELS[band] or band]
	end
end
do
	-- Each hub (by English name) and its pages in order, with their icons
	-- (or a function that gives one).
	local HUBS = {
		-- (One home per kind of game frame, 2026-11-16: a band per kind of frame
		-- holding all its pages: when it shows (its section of the HUD page, an
		-- icon each: CreateCombatPanel's HUD_ICONS, placed by their before),
		-- its rules, then its looks. What Shows: what's for all of them. label:
		-- the hub's name as shown, its pages' ids staying "UI Manager"'s and the
		-- Style pages' theirs.)
		-- (plain: its icons in one row, no bands or their names: about one icon
		-- a kind of frame now, its pages its tabs, 2026-11-16.)
		-- (groups: its icons in three groups in the row, each on its colored band, the
		-- General (HUD) icon first on its own,
		-- 2026-11-16: Combat (you and the fight), Nameplates (over units), Info
		-- (the screen's edges: any icon not listed). Each a line in the left list.)
		-- (collapse: each group just its first icon till one of its pages is
		-- picked, as the Style hub's, 2026-11-17.)
		{ name = "UI Manager", label = "Interface", plain = true, collapse = true,
			-- (Its note, "Addon frames moved to the Addons hub >", gone 2026-12-06, user.)
			-- (Addons: the Addons hub's pages, its own hub till 2026-12-09, the
			-- user: "make the settings simpler", one line fewer in the left list.
			-- Ids kept. Advanced Frames' own icons (canvas.hubTabs) listed too:
			-- an icon not listed goes to Info.)
			groups = { order = { "Combat", "Nameplates", "Info", "Addons" }, other = "Info",
				["Advanced Frames"] = "Addons", ["Addon Find Frames"] = "Addons", ["Addon Scan Frames"] = "Addons", ["Addon Loaded"] = "Addons", ["Addon Not Running"] = "Addons",
				["Addon Support Files"] = "Addons", ["Addon Support"] = "Addons", ["Addon Links"] = "Addons",
				["Addon Conflicts"] = "Addons",
				["HUD:hud"] = false, ["HUD:units"] = "Combat", ["HUD:prd"] = "Combat", ["HUD:party"] = "Combat", ["HUD:bars"] = "Combat",
				-- (Timers, the rows once called Trackers: in Info since 2026-11-18, user.)
				["HUD:buffs"] = "Combat", ["HUD:combat"] = "Info", ["HUD:cdm"] = "Combat",
				-- (Range Hint: in Info 2026-11-25 till it became Range Vision, a Vision, 2026-12-02.)
				["HUD:swingtimer"] = "Combat", Gamepad = "Combat",
				-- (Combat Text: its own icon since 2026-12-11, out of the Style hub, the user.)
				["Combat Text Style"] = "Combat",
				Nameplates = "Nameplates" },
			colors = {
			["Combat"] = { 0.35, 0.6, 0.9 }, Nameplates = { 0.85, 0.55, 0.25 }, Info = { 0.45, 0.75, 0.45 },
			Addons = { 0.65, 0.45, 0.9 },
			["What Shows"] = { 0.75, 0.65, 0.45 }, Mouseover = { 0.35, 0.6, 0.9 }, ["Unit Frames"] = { 0.35, 0.6, 0.9 },
			["Party & Raid"] = { 0.35, 0.6, 0.9 }, ["Action Bars"] = { 0.35, 0.6, 0.9 }, Chat = { 0.35, 0.6, 0.9 },
			Tooltips = { 0.35, 0.6, 0.9 }, ["Map & Quests"] = { 0.35, 0.6, 0.9 },
			["Buffs & Debuffs"] = { 0.35, 0.6, 0.9 }, Timers = { 0.35, 0.6, 0.9 }, ["Menus & Info"] = { 0.35, 0.6, 0.9 },
			["Cooldown Manager"] = { 0.35, 0.6, 0.9 },
			["Swing Timer"] = { 0.35, 0.6, 0.9 }, Gamepad = { 0.35, 0.6, 0.9 },
		}, pages = {
			-- (A standard: your faction's battle banner.)
			{ "Standard Frames", function()
				return UnitFactionGroup("player") == "Horde" and "Interface\\Icons\\INV_BannerPVP_01"
					or "Interface\\Icons\\INV_BannerPVP_02"
			end, label = "HUD", section = "What Shows" },
			-- (Mouse: what the pointer brings up, the pointer itself and what it shows, 2026-11-16.)
			-- (The frames, the HUD's top down; combat text last, over heads.)
			-- (Each its own page since 2026-12-26, one list of its frames: UI/ShowPages.lua. Their looks: the Style hub's.)
			{ "HUD:units", "Interface\\Icons\\INV_Misc_Head_Human_01", label = "Unit Frames", section = "Unit Frames" },
			{ "HUD:prd", ns.HELP_DISC:gsub("HelpDisc$", "PersonalResources"), label = "Personal Resources", section = "Unit Frames" },
			{ "HUD:party", "Interface\\Icons\\INV_Misc_GroupNeedMore", label = "Party & Raid", section = "Party & Raid" },
			{ "HUD:bars", "Interface\\Icons\\Ability_DualWield", label = "Action Bars", section = "Action Bars" },
			{ "Gamepad", "Interface\\Icons\\INV_Gizmo_01", label = "Gamepad Frames", section = "Gamepad" },
			-- (The frames' looks: the Style hub's since 2026-11-17.)
			-- (One page for both since 2026-12-26: UI/ShowHeads.lua.)
			{ "Nameplates", "Interface\\Icons\\Ability_Hunter_SniperShot", label = "Nameplates & Names", section = "Nameplates" },
			{ "HUD:chat", "Interface\\Icons\\INV_Scroll_03", label = "Chat", section = "Chat" },
			{ "HUD:minimap", "Interface\\Icons\\INV_Misc_Map_01", label = "Minimap", section = "Map & Quests" },
			-- (Three pages of their own since 2026-12-26: UI/ShowMouse.lua. Its picture the game's own mouse pointer.)
			{ "Mouseover groups", "Interface\\Cursor\\Point", label = "Mouseover", section = "Mouseover" },
			{ "Tooltips", "Interface\\Icons\\INV_Misc_Book_09", section = "Mouseover" },
			{ "Cursor Hide", "Interface\\Icons\\INV_Misc_Eye_01", label = "Cursor", section = "Mouseover" },
			-- (A quest giver's "!", drawn sharp at 128 px: Media/make_quest_icon.py, 2026-11-16.)
			{ "HUD:quests", ns.HELP_DISC:gsub("HelpDisc$", "QuestTracker"), label = "Objective Tracker", section = "Map & Quests" },
			{ "HUD:buffs", "Interface\\Icons\\Spell_Holy_WordFortitude", label = "Buffs & Debuffs", section = "Buffs & Debuffs" },
			{ "HUD:combat", "Interface\\Icons\\INV_Misc_PocketWatch_01", label = "Timers", section = "Timers" },
			-- (Cooldown Manager and Swing Timer: icons of their own after Timers',
			-- 2026-11-17, each its own Show in then these pages; the Timers icon's
			-- tabs from 2026-11-16. Breath Bar, its third tab, parked then:
			-- MirrorTimerStyle.lua's BREATH_PARKED.)
			{ "Cooldown Manager", "Interface\\Icons\\Spell_Nature_TimeStop", section = "Cooldown Manager",
				tabOf = "HUD:cdm" },
			{ "HUD:swingtimer", "Interface\\Icons\\INV_Sword_04", label = "Swing Timer", section = "Swing Timer" },
			{ "HUD:interface", "Interface\\Icons\\INV_Misc_Bag_07", label = "Menus & Info", section = "Menus & Info" },
			-- (Each frame's look: a Style tab on its icon's page since 2026-12-11 (the Style
			-- hub's 2026-11-17 till then), tabOf the icon, the tab's place its SHOW_IN_TABS
			-- list's (StylePages.lua). Several on one icon: one Style tab, a row of theirs
			-- under it (ns.PageTabs). Ids kept.)
			{ "Unit Style", "Interface\\Icons\\INV_Misc_Head_Human_01", label = "Unit Frames", tabOf = "HUD:units", look = "Style", lookTabs = true },
			{ "Unit Cast Style", "Interface\\Icons\\Spell_Nature_Lightning", label = "Cast Bars", tabOf = "HUD:units", look = "Style", lookTabs = true },
			{ "Personal Style", ns.HELP_DISC:gsub("HelpDisc$", "PersonalResources"), label = "Personal Resources",
				tabOf = "HUD:prd", look = "Style" },
			{ "Raid Style", "Interface\\Icons\\INV_Misc_GroupNeedMore", label = "Raid Frames", tabOf = "HUD:party", look = "Style" },
			{ "Action Style", "Interface\\Icons\\Ability_DualWield", label = "Action Bars", tabOf = "HUD:bars", look = "Style" },
			-- (look: the one look of its frame's page, no tabs over it. The top line's last step, by that word, after
			-- its frame's page, the way back; the On/Off there is the look's own. lookTabs: two looks, On/Off on their tabs. 2026-12-26.)
			-- (Combat Text: your damage and healing numbers over heads, an icon of its own in
			-- Combat (the user, 2026-12-11: it has no other page). Text on You, yours beside
			-- you, opened from its card there (no tabs since 2026-12-28; forget: the icon opens Combat Text):
			-- WoW Forever only (SelfTextMenu.lua makes no page on retail).)
			{ "Combat Text Style", "Interface\\Icons\\Ability_Warrior_Riposte", label = "Combat Text" },
			{ "Self Text Style", "Interface\\Icons\\Spell_Holy_PowerWordShield", label = "Text on You",
				tabOf = "Combat Text Style", look = "Text on You", forget = true },
			-- (Nameplates' looks: one Style tab, their row under it. Smart (Nameplate Marks)
			-- a second icon of Nameplate Style's canvas, tabOf Nameplates too.)
			{ "Nameplate Style", "Interface\\Icons\\Ability_Marksmanship", label = "Nameplates", tabOf = "Nameplates", look = "Nameplate Style" },
			-- (Smart's rows as a grid, opened from Nameplate Style's Your own rules, no tab of its own. Quick,
			-- Default, Layout, Auras and Cast Bars were pages here till 2026-12-24: all on Nameplate Style.)
			{ "Nameplate Marks", "Interface\\Icons\\Ability_Marksmanship", label = "Smart", tabOf = "Nameplates", look = "Smart" },
			{ "Name Style", "Interface\\Icons\\INV_Misc_Note_02", label = "Names", tabOf = "Nameplates", look = "Name Style" },
			{ "Tooltip Style", "Interface\\Icons\\INV_Misc_Note_05", label = "Tooltips", tabOf = "Tooltips", look = "Style" },
			{ "Minimap Style", "Interface\\Icons\\INV_Misc_Map02", label = "Minimap", tabOf = "HUD:minimap", look = "Style" },
			-- (Combat Text and Text on You: Info's Combat Text icon 2026-12-05 to
			-- 2026-12-09, back in the Style hub since, the user's pick.)
			-- (Addons, the last band: the Addons hub's pages till 2026-12-09. Loaded:
			-- the Advanced Frames page, its Find frames, Not running and Support
			-- files icons its own (canvas.hubTabs); Custom Support: CreateQualityPanel's
			-- end, only with one of its addons loaded; Links: FrameLinks.lua, every
			-- frame's Addon Reveal Link tab; Conflicts: Conflicts.lua, only with an
			-- addon that has rows loaded.)
			-- (One page since 2026-12-23: Addons, UI/AddonsPage.lua, its list and a page per addon.
			-- Custom Support, Links and Conflicts are its tabOf: no line, opened from it by name.)
			{ "Advanced Frames", "Interface\\Icons\\INV_Misc_Gear_01", label = "Addons", section = "Addons" },
			{ "Addon Support", "Interface\\Icons\\INV_Misc_Gear_02", label = "Custom Support", section = "Addons", tabOf = "Advanced Frames" },
			{ "Addon Links", "Interface\\Icons\\INV_Misc_Gear_08", label = "Links", section = "Addons", tabOf = "Advanced Frames" },
			{ "Addon Conflicts", "Interface\\Icons\\Ability_Warrior_Disarm", label = "Conflicts", section = "Addons", tabOf = "Advanced Frames" },
		} },
		-- (master: Enable Cameras; its pages with no switch of their own show Off with it)
		{ name = "Camera", master = "cameraModes", colors = { Cameras = { 0.35, 0.6, 0.9 }, ["Special Cams"] = { 0.55, 0.45, 0.9 } },
			pages = {
			-- (In no section, a band of its own at the top: Enable Cameras is the
			-- hub's master, Shoulder and Skyriding Cam under it too: Core.lua's PAGE_SWITCH.)
			{ "Cameras", "Interface\\Icons\\INV_Misc_Spyglass_03", label = "General" },
			-- (Special Cams before Auto Cams, in the left list too (its lines go by
			-- this order), as on the Camera page: the user,
			-- 2026-12-10, "should be shoulder cam first".)
			-- (Surge Forward's own icon, from the game: SkyrideCam.lua, retail.)
			{ "Skyriding Cam", function()
				local get = C_Spell and C_Spell.GetSpellTexture
				local ok, icon = pcall(get or error, 372608)
				return ok and icon or "Interface\\Icons\\INV_Misc_Spyglass_02"
			end, section = "Special Cams" },
			-- (Special Cams, 2026-11-15: the two that change how the camera follows you as you play.)
			{ "Shoulder Cam", "Interface\\Icons\\INV_Shoulder_02", section = "Special Cams" }, -- (ShoulderCam.lua)
			-- (folded: no line in the left list; Auto Cams is one page since 2026-12-25 and opens these from it.)
			{ "Scenes", "Interface\\Icons\\Spell_Holy_MindVision", section = "Cameras", folded = true }, -- (built with Cameras: CreateCamerasPanel)
			-- (TriggersPage.lua: the list; its other pages tabs on it, or opened from a row)
			{ "Triggers", "Interface\\Icons\\INV_Misc_PocketWatch_02", section = "Cameras", folded = true },
			{ "Trigger Priority", "Interface\\Icons\\INV_Misc_PocketWatch_02", tabOf = "Triggers" },
			{ "Trigger Log", "Interface\\Icons\\INV_Misc_PocketWatch_02", tabOf = "Triggers" },
			{ "Trigger Settings", "Interface\\Icons\\INV_Misc_PocketWatch_02", tabOf = "Triggers",
				forget = true }, -- (one trigger's page: not reopened by the icon, Select)
			{ "Camera Scripts", "Interface\\Icons\\INV_Scroll_05", label = "Scripts", section = "Cameras", folded = true }, -- (CameraScriptsPage.lua)
			{ "My Shots", "Interface\\Icons\\INV_Misc_Spyglass_02", section = "Cameras", folded = true }, -- (ShotsPage.lua)
			-- (In no section, so its line comes after Auto Cams'.)
			{ "Quick Cams", "Interface\\Icons\\Ability_Whirlwind" }, -- (Camera/QuickCams.lua)
			-- (Controls, last, 2026-12-22, the user: the camera menu as a folder. Turning, Sway, Mouse and
			-- Wheel as its tabs; Camera/ShoulderCam.lua builds it.)
			{ "Controls", "Interface\\Icons\\INV_Misc_Gear_08" },
			-- (Camera Settings: the Dev hub's since 2026-12-09, so the Camera hub
			-- shows what players see.)
		} },
		-- (label: the name on its icon, when the page is registered under another)
		-- (the look and the sound: the visual effects' pages, then Audio)
		{ name = "Atmosphere", colors = { Tint = { 0.9, 0.6, 0.3 }, Visuals = { 0.65, 0.45, 0.9 }, Audio = { 0.3, 0.7, 0.5 } }, pages = {
			{ "Effects", "Interface\\Icons\\Spell_Holy_Restoration", label = "General" }, -- (in no section: a band of its own)
			-- (The tint's three pages since 2026-12-18, each a sidebar entry: Time of day (page "Tint": the tint
			-- effect's switch and Show in row), Zones, and the Color tint ("Tint Style"). Their own section, Tint,
			-- ahead of Visuals since 2026-12-18 (the user: "they should both fall under a Tint section"); the
			-- Overview shows page "Tint" as the section's own line, UI/OverviewPage.lua LEAD_ROW.)
			{ "Tint", "Interface\\Icons\\INV_Misc_Gem_Variety_02", label = "Time of day", section = "Tint" },
			{ "Tint Zones", "Interface\\Icons\\INV_Misc_Gem_Variety_02", label = "Zones", section = "Tint" },
			{ "Tint Style", "Interface\\Icons\\INV_Misc_Gem_Variety_02", label = "Color tint", section = "Tint" },
			{ "Letterbox", "Interface\\Icons\\Spell_Shadow_ShadesOfDarkness", section = "Visuals" },
			-- (Weather: its own icon since 2026-11-23, out of General; its Style tab the Style hub's.)
			{ "Weather", "Interface\\Icons\\Spell_Frost_IceStorm", section = "Visuals" },
			-- (Screen Effects: its own icon since 2026-12-06, out of General.)
			{ "Screen Effects", "Interface\\Icons\\Spell_Shadow_DetectInvisibility", section = "Visuals" },
			{ "Graphics+", "Interface\\Icons\\INV_Misc_Gem_Pearl_04", label = "Graphics Boost", section = "Visuals" },
			{ "Audio", "Interface\\Icons\\INV_Misc_Drum_01", section = "Audio" },
			-- (The effects' looks: on their own pages, no Style tab since 2026-12-26, Atmosphere/VisualsPages.lua.)
		} },
		-- (Every look in one hub, 2026-11-17: General (Enable Style, the theme,
		-- the recolor), then a band each for the Interface's frames (as the
		-- Interface hub's icons: Combat, then Nameplates, then Info), the
		-- Visions and Atmosphere. The pages' ids kept; the Interface, Visions
		-- and Atmosphere hubs keep when each shows, ns.PageTabs splitting their
		-- shared tab lists by hub.)
		-- (collapse: each band just its first icon, opening as one of its pages is picked.)
		-- (sub: a group inside its band, as its own hub's: the Interface hub's
		-- Combat, Nameplates and Info, the Visions hub's Combat, World and Moments,
		-- 2026-11-19. Each its own band under its section's name, its own line
		-- in the left list under the section's; colors "Section/sub", as there.)
		{ name = "Style", collapse = true, colors = { Interface = { 0.35, 0.6, 0.9 }, Visions = { 0.85, 0.3, 0.25 },
			Atmosphere = { 0.65, 0.45, 0.9 },
			["Interface/Combat"] = { 0.35, 0.6, 0.9 }, ["Interface/Nameplates"] = { 0.85, 0.55, 0.25 },
			["Interface/Info"] = { 0.45, 0.75, 0.45 },
			["Visions/Combat"] = { 0.85, 0.3, 0.25 }, ["Visions/World"] = { 0.35, 0.6, 0.9 },
			["Visions/Moments"] = { 0.7, 0.45, 0.85 } }, pages = {
			{ "Style General", "Interface\\Icons\\INV_Misc_Gear_08", label = "Style" }, -- (StylePage.lua: one page, 2026-12-26; forget: its line opens it, not one of these)
			{ "Style Themes", "Interface\\Icons\\INV_Misc_Gear_08", label = "Your themes", tabOf = "Style General", forget = true }, -- (GeneralStyle.lua)
			{ "Style Overrides", "Interface\\Icons\\INV_Misc_Gear_08", tabOf = "Style General", forget = true }, -- (StyleOverrides.lua)
			{ "Interface Recolor", "Interface\\Icons\\INV_Misc_Gem_01", tabOf = "Style General", forget = true }, -- (InterfaceRecolor.lua: the Themes tab's last)
			-- (All Visions, the look every Vision shares (VisionsStyle.lua): a tab of Style General's
			-- since 2026-12-11, the user ("i dont think i like it here. should just be per vision"):
			-- Visions General's Style tab that morning. With Style left out: still there, PageGroups.)
			{ "Visions Style", "Interface\\Icons\\INV_Misc_Book_11", label = "All Visions", tabOf = "Style General", forget = true },
			-- (Every frame's, Vision's and effect's look: a Style tab on its own page since
			-- 2026-12-11, the user ("style per page, a master page that shows all the
			-- styles"): each in its feature's hub below, tabOf its page; ns.STYLE_PAGES.
			-- This hub keeps what's for everything, and Pages, every look as a card.)
		} },
		-- (Everything about nameplates, listed after Interface: which show
		-- (General: the Nameplates page, its id kept), the icons on them, then
		-- their looks (Look: still Style > General's Enable Style and theme;
		-- ids kept). name: not "Nameplates", the General page's id.)
		-- (General and the dev copy's Wind Guide in no section: plain icons)
		{ name = "Visions", colors = { Combat = { 0.85, 0.3, 0.25 }, World = { 0.35, 0.6, 0.9 }, Moments = { 0.7, 0.45, 0.85 } }, pages = {
			-- (General: every Vision as a card, 2026-11-16. VisionsStyle.lua: the
			-- look they share. Each in no section, a band of its own.)
			{ "Visions General", "Interface\\Icons\\INV_Misc_Book_11", label = "General" },
			{ "Heal Vision", "Interface\\Icons\\Spell_Holy_FlashHeal", section = "Combat" },
			-- (tabOf: no icon of its own, a folder tab on that page's (ns.PageTabs))
			{ "Damage Vision", "Interface\\Icons\\Ability_Warrior_Rampage", section = "Combat" }, -- (DamageVision.lua)
			{ "Vitals Vision", "Interface\\Icons\\Spell_Shadow_LifeDrain02", section = "Combat" },
			-- (Range Vision: Range Hint, a Vision since 2026-12-02, the user.)
			{ "Range Vision", "Interface\\Icons\\INV_Misc_Spyglass_03", section = "Combat" },
			{ "Quest Vision", "Interface\\Icons\\INV_Misc_Head_Dragon_01", section = "World" },
			{ "Roll Vision", "Interface\\Icons\\INV_Misc_Dice_01", section = "World" },
			{ "Duel Vision", "Interface\\Icons\\Ability_DualWield", section = "World" },
			{ "Death Vision", "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01", section = "World" }, -- (Tint.lua)
			-- (Moments: was RP, the role-play ones, 2026-11-17; renamed 2026-12-08, the user: Card Vision is not role-play)
			{ "Teleport Vision", "Interface\\Icons\\Spell_Arcane_TeleportStormWind",
				section = "Moments" }, -- (TeleportVision.lua; its tooltip: ns.TILE_TOOLTIPS)
			{ "Emote Vision", "Interface\\Icons\\Spell_Holy_PrayerOfFortitude", section = "Moments" }, -- (EmotePage.lua)
			-- (CardsPage.lua's: Battle Vision's and Story Vision's moments, one page)
			{ "Card Vision", "Interface\\Icons\\INV_Misc_Book_09", section = "Moments" },
			{ "Craft Vision", "Interface\\Icons\\Trade_Alchemy", section = "Moments" }, -- (CraftVision.lua; Moments since 2026-12-23, the user; players' too since 2026-12-24)
			{ "Wind Guide", "Interface\\Icons\\Spell_Nature_Cyclone", dev = true },
			-- (Each Vision's look: a Style tab on its page since 2026-12-11 (the Style hub's
			-- till then, here only with Style left out), tabOf the Vision. Ids kept. All Visions:
			-- Style General's tab, in the Style hub above.)
			{ "Vitals Style", "Interface\\Icons\\Spell_Shadow_LifeDrain02", label = "Vitals", tabOf = "Vitals Vision" },
		} },
		-- (Wheels: a band of its own here since 2026-12-05, the user, "do the ...
		-- wheels band": its own hub under this one till then, a second line in
		-- the left list. WheelsPage.lua's pages, ids kept; the master wheel first.)
		{ name = "Quality of life", label = "Quality of Life", colors = { Helpers = { 0.3, 0.7, 0.5 },
			Wheels = { 0.65, 0.45, 0.9 } }, pages = {
			{ "General", "Interface\\Icons\\INV_Misc_Bag_07" },
			-- (Settings: General's groups and switch since 2026-12-06, the user.)
			{ "Quality Settings", "Interface\\Icons\\INV_Misc_EngGizmos_01", label = "Settings", section = "Helpers" },
			{ "Fishing", "Interface\\Icons\\Trade_Fishing", section = "Helpers" },
			{ "Hunter", "Interface\\Icons\\INV_Weapon_Bow_07", section = "Helpers" },
			{ "Druid", "Interface\\Icons\\Ability_Druid_CatForm", section = "Helpers" }, -- (Druid.lua)
			{ "Keyboard Map", "Interface\\Icons\\INV_Misc_Note_06", section = "Helpers" }, -- (KeyboardMap.lua)
			{ "Master wheel", "Interface\\Icons\\Spell_Nature_WispSplode", label = "Master Wheel", section = "Wheels" },
			{ "Your wheels", "Interface\\Icons\\INV_Misc_Note_01", label = "Your Wheels", section = "Wheels" },
			{ "Camera wheel", "Interface\\Icons\\INV_Misc_Spyglass_03", label = "Camera Wheel", section = "Wheels" },
			{ "Menu wheel", "Interface\\Icons\\INV_Misc_Gear_01", label = "Menu Wheel", section = "Wheels" },
			{ "Marker wheel", "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8", label = "Marker Wheel", section = "Wheels" },
			{ "Ground marker wheel", "Interface\\TargetingFrame\\UI-RaidTargetingIcon_6", label = "Ground Marker Wheel",
				section = "Wheels" },
			{ "Vision wheel", "Interface\\Icons\\Ability_EyeOfTheOwl", label = "Vision Wheel", section = "Wheels" },
		} },
		-- (The Addons hub: the Interface hub's Addons band since 2026-12-09.)
		-- Help & Community (2026-12-05, the user: "combine community and help"):
		-- where to read up and report a problem, the tools for when something
		-- looks wrong, what's new and the people. Id kept "Help": OpenOptions("Help") opens
		-- the hub at its first page; the old Community hub's name opens New
		-- features (MOVED_PAGES). (Its Module Editor went to the Dev hub: a Dev
		-- band line right above the Dev hub's, q65e1.)
		{ name = "Help", label = "Help & Community", colors = { Tools = { 0.85, 0.65, 0.2 },
			Updates = { 0.35, 0.6, 0.9 }, Community = { 0.3, 0.7, 0.5 } }, pages = {
			{ "Help", "Interface\\Icons\\INV_Misc_QuestionMark" }, -- (WhatsNew.lua)
			{ "Why showing", "Interface\\Icons\\Ability_Hunter_EagleEye", label = "Why Is It Hidden?",
				section = "Tools" }, -- (Why.lua)
			{ "Profiler", "Interface\\Icons\\INV_Misc_PocketWatch_02", section = "Tools" }, -- (ProfilerPage.lua)
			{ "Game settings", "Interface\\Icons\\INV_Gizmo_02", label = "Game Settings",
				section = "Tools" }, -- (GameSettingsPage.lua)
			{ "New features", "Interface\\Icons\\INV_Misc_Gift_01", label = "New Features", section = "Updates" },
			{ "All changes", "Interface\\Icons\\INV_Misc_Book_11", label = "All Changes", section = "Updates" },
			-- (Links: the guide and where to report a problem, off the Help page
			-- 2026-12-17, the user; id "Help Links", as the Addons band's "Links" is "Addon Links".)
			{ "Help Links", "Interface\\Icons\\INV_Misc_Book_09", label = "Links", section = "Community" }, -- (WhatsNew.lua)
			{ "Socials", "Interface\\Icons\\INV_Letter_15", section = "Community" },
			{ "Thanks", "Interface\\Icons\\INV_ValentinesCard02", section = "Community" },
		} },
		-- (The dev copy's own hub: none of its pages are in the release, so neither is it.)
		{ name = "Dev", pages = {
			{ "Addon Support Tools", "Interface\\Icons\\INV_Misc_Gear_02", dev = true }, -- (AddonToolsPage.lua: the Addons page's older parts, the Lab, Check all)
			{ "Held Game Settings", "Interface\\Icons\\INV_Gizmo_02", dev = true }, -- (HeldSettingsPage.lua)
			{ "Plate Switches", "Interface\\Icons\\INV_Misc_Spyglass_03", dev = true }, -- (PlateSwitchesPage.lua)
			{ "Name Sizing", "Interface\\Icons\\INV_Misc_Spyglass_02", dev = true }, -- (NameSizingPage.lua: how names are sized, Forever)
			{ "Demo Commands", "Interface\\Icons\\INV_Misc_Film_01", dev = true }, -- (DemoHub.lua)
			{ "Minimap Copy", "Interface\\Icons\\INV_Misc_Map_01", dev = true }, -- (MinimapCopy.lua)
			{ "Themes 2.0", "Interface\\Icons\\INV_Misc_Gem_Variety_01", dev = true }, -- (ThemesTwo.lua: the next themes, before their release)
			{ "Module Editor", "Interface\\Icons\\INV_Misc_Wrench_01", dev = true }, -- (ModuleEditor.lua)
			-- (Camera settings no script step uses, a tab per camera: out of the
			-- Camera hub 2026-12-09, the user's pick, so that hub is the players'.)
			{ "Camera Settings", "Interface\\Icons\\Trade_Engineering", dev = true }, -- (settings no script step uses)
		} },
	}
	-- Pages sharing one icon, a folder tab each, where this client has more
	-- than one of them: the first it has gets the icon, named label; the rest
	-- are its tabs (tabOf). Each page: { English name, tab name, tab tip }.
	-- (None now, 2026-11-16: the HUD page's sections are icons in their bands,
	-- HUD_ICONS, and a frame's own pages tabs of its icon, ns.ShowInTabs. Kept
	-- for a group to come: { label, master, switches, pages = { { page, tab, tip } } }.)
	local PAGE_GROUPS = {}
	-- (Whether this client makes the page: as the calls at the end of this file decide.)
	local GROUP_HAS = {}
	local groupsDone
	-- (Once, as the first page comes into its hub: each group's pages this
	-- client has, and their icon and tabs set on HUBS' entries.)
	local function PageGroups()
		if groupsDone then return end
		groupsDone = true
		-- (The Visions' and Atmosphere effects' looks moved into their hubs here with
		-- Style left out (2026-12-06): in them for good since 2026-12-11, HUBS above.
		-- All Visions, a tab of Style General's: Visions General's with Style left out,
		-- made with Visions (ns.KeptLookPage). Once, before the first page comes in.)
		if not ns.ModuleLoaded("style") and ns.ModuleLoaded("visions") then
			local styleHub, visionsHub
			for _, hub in ipairs(HUBS) do
				if hub.name == "Style" then styleHub = hub elseif hub.name == "Visions" then visionsHub = hub end
			end
			for i = #(styleHub and styleHub.pages or {}), 1, -1 do
				local page = styleHub.pages[i]
				if page[1] == "Visions Style" and visionsHub then
					table.remove(styleHub.pages, i)
					table.insert(visionsHub.pages, { page[1], page[2], tabOf = "Visions General", label = page.label })
				end
			end
		end
		for _, group in ipairs(PAGE_GROUPS) do
			local have = {}
			for _, each in ipairs(group.pages) do
				if GROUP_HAS[each[1]]() then have[#have + 1] = each end
			end
			group.have = have
			-- (One page here: no icon of the group's, so no switch over that page.)
			if group.master then ns.SetPageMaster(group.switches, #have > 1 and group.master or nil) end
			if #have > 1 then
				for _, hub in ipairs(HUBS) do
					for _, page in ipairs(hub.pages) do
						for i, each in ipairs(have) do
							if page[1] == each[1] then
								if i == 1 then page.label = group.label else page.tabOf = have[1][1] end
							end
						end
					end
				end
			end
		end
	end
	-- Pages still being worked on: "(WIP)" after the name on their icon's mouseover.
	-- (dev = true on a page above: it's only in the dev copy (CinematicDev.toc), and
	-- its icon has a red X over it and "(dev only)" on mouseover. Every dev-only
	-- page gets it.)
	local WIP_PAGES = { ["Wind Guide"] = true }
	local TILE, TILE_GAP, EDGE = 36, 6, 12
	local BAR = 30 -- (the search box and Reset page, above the icons)
	local byName = {} -- tile by the name its page was registered under (English or shown)
	-- (the icon lit for a tile: its own, or for a page's other tab the page's)
	local function Lit(tile)
		return tile and tile.tabOf and byName[tile.tabOf] or tile
	end

	local LABEL_H, BAND_PAD, SECTION_GAP = 14, 4, 10 -- (a section's name above its band; bands apart)
	local BELOW = 10 -- (room under the icons, above the line to the page)
	local GOLD = { 1, 0.82, 0 }

	local PLAIN = { 0.6, 0.55, 0.45 } -- (a band of pages in no section)

	-- A section's band: a fill and an edge in its color (gold while one of its
	-- pages is shown, faded otherwise), its name above in the same color.
	local function PaintBands(hub)
		if not hub.bands then return end
		local current = hub.current and Lit(hub.current)
		for _, band in pairs(hub.bands) do
			local lit = current and band.tiles and band.tiles[current]
			local c = lit and GOLD or hub.colors and (hub.colors[band.section] or hub.colors[band.parent]) or PLAIN
			band:SetColorTexture(c[1], c[2], c[3], lit and 0.14 or 0.08)
			for _, line in ipairs(band.edges) do line:SetColorTexture(c[1], c[2], c[3], lit and 0.45 or 0.25) end
			if lit then band.label:SetTextColor(c[1], c[2], c[3])
			else band.label:SetTextColor(c[1] * 0.6 + 0.15, c[2] * 0.6 + 0.15, c[3] * 0.6 + 0.15) end
		end
		-- (A section's name over its groups' bands: gold while one of its pages shows.)
		for _, head in ipairs(hub.heads or {}) do
			local lit = current and current.section == head.section
			local c = lit and GOLD or hub.colors and hub.colors[head.section] or PLAIN
			if lit then head:SetTextColor(c[1], c[2], c[3])
			else head:SetTextColor(c[1] * 0.6 + 0.15, c[2] * 0.6 + 0.15, c[3] * 0.6 + 0.15) end
			head.line:SetColorTexture(c[1], c[2], c[3], lit and 0.6 or 0.45)
		end
	end

	-- (A section's name over its groups (page.sub), a line after it out to its
	-- last band's end; one each time it starts a row.)
	local function Head(hub, i)
		hub.heads = hub.heads or {}
		local head = hub.heads[i]
		if head then return head end
		head = hub.frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		head.searchSkip = true
		head.line = hub.frame:CreateTexture(nil, "BORDER")
		head.line:SetHeight(1)
		hub.heads[i] = head
		return head
	end

	-- (key: the section ("Section/sub" for a group in it), or the place of a run
	-- of pages in none, its band unnamed. section: its color's key; label: the
	-- name over it; parent: its section, for the color when it has none.)
	local function Band(hub, key, section, label, parent)
		hub.bands = hub.bands or {}
		local band = hub.bands[key]
		if band then return band end
		band = hub.frame:CreateTexture(nil, "BACKGROUND")
		band.section, band.parent = section, parent
		band.edges = {}
		for i, sides in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" },
			{ "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
			local line = hub.frame:CreateTexture(nil, "BORDER")
			line:SetPoint(sides[1], band)
			line:SetPoint(sides[2], band)
			if i <= 2 then line:SetHeight(1) else line:SetWidth(1) end
			band.edges[i] = line
		end
		band.label = hub.frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		band.label:SetPoint("BOTTOMLEFT", band, "TOPLEFT", 2, 2)
		band.label:SetText(label and L[label] or "")
		band.label.searchSkip = true
		hub.bands[key] = band
		return band
	end

	local MIN_TILE = 28 -- (icons shrink this far to keep the bands on one row)

	-- A hub with sections: each section's pages on its band, the bands in one
	-- row, the icons a little smaller if that keeps them there (a band that
	-- still won't fit starts another).
	local function SectionLayout(hub, width)
		local runs = {}
		for _, tile in ipairs(hub.tiles) do
			local run = runs[#runs]
			if not run or run.section ~= tile.section or run.sub ~= tile.sub then
				run = { section = tile.section, sub = tile.sub }
				runs[#runs + 1] = run
			end
			run[#run + 1] = tile
		end
		-- (A section with groups in it (page.sub: the Style hub's, 2026-11-19):
		-- its name in a row of its own over them, each group's band named for
		-- the group, closer together than the sections.)
		-- (Then every section's name goes up there, Atmosphere's too, its band
		-- unnamed; sections further apart than the groups in one.)
		local HEAD = 0
		for _, run in ipairs(runs) do
			if run.sub then HEAD = LABEL_H end
		end
		local headed = {}
		for _, run in ipairs(runs) do
			if HEAD > 0 and run.section then headed[run.section] = true end
		end
		local SUB_GAP, HEAD_GAP = 6, 22
		local function Gap(before, run)
			if HEAD == 0 then return SECTION_GAP end
			return before.section == run.section and SUB_GAP or HEAD_GAP
		end
		-- (hub.collapse: a band shows just its first icon till one of its pages
		-- is picked, the rest coming out then; the Style hub's, 2026-11-17.
		-- With groups: a section none of whose pages is picked shows just its
		-- first icon, unnamed under the section's name, its other groups put
		-- away; the picked one's section shows each group's first, 2026-11-19.)
		local count = #hub.tiles
		if hub.collapse then
			local lit = hub.current and Lit(hub.current)
			local litSection = lit and lit.section
			local kept, seen = {}, {}
			for _, run in ipairs(runs) do
				local open = not run.section
				for _, tile in ipairs(run) do
					if tile == lit then open = true end
				end
				local shut = headed[run.section] and run.section ~= litSection
				if shut and seen[run.section] then
					-- (a later group of a shut section: all of it put away)
					for i = #run, 1, -1 do
						run[i]:Hide()
						run[i] = nil
						count = count - 1
					end
				else
					if not open then
						for i = #run, 2, -1 do
							run[i]:Hide()
							run[i] = nil
							count = count - 1
						end
					end
					run.shut = shut
					seen[run.section or false] = true
					kept[#kept + 1] = run
				end
			end
			runs = kept
		end
		-- (all but the icons themselves: gaps, band padding, the page's edges)
		local fixed = EDGE * 2
		for index, run in ipairs(runs) do
			fixed = fixed + (#run - 1) * TILE_GAP + BAND_PAD * 2 + (index > 1 and Gap(runs[index - 1], run) or 0)
		end
		local size = math.max(MIN_TILE, math.min(TILE, math.floor((width - fixed) / math.max(1, count))))
		local high = size + BAND_PAD * 2
		local x, y = EDGE, -BAR - EDGE
		local used = {}
		local heads, head = 0, nil
		-- (pages in no section: a band of their own too, with no name)
		for index, run in ipairs(runs) do
			local wide = #run * (size + TILE_GAP) - TILE_GAP + BAND_PAD * 2
			local key = run.section and (run.sub and run.section .. "/" .. run.sub or run.section) or index
			-- (In a section with groups: a group's band named for it, one in none
			-- (All Visions) or a shut section's unnamed under the section's name.
			-- Named each layout: a band shut one time, open the next.)
			local label = (not run.shut and run.sub) or (not headed[run.section] and run.section) or nil
			local band = Band(hub, key, run.sub and key or run.section, label, run.section)
			band.label:SetText(label and L[label] or "")
			-- (A name wider than its few icons: the next band starts past the
			-- name, so the two names never run together.)
			local room = math.max(wide, band.label:GetStringWidth() + 4)
			local at = index > 1 and x + Gap(runs[index - 1], run) or x
			if x > EDGE and at + room > width - EDGE then
				x, y, head = EDGE, y - HEAD - LABEL_H - high - TILE_GAP, nil
			else
				x = at
			end
			if headed[run.section] then
				if not head or head.section ~= run.section then
					heads = heads + 1
					head = Head(hub, heads)
					head.section, head.x1 = run.section, x
					head:SetText(L[run.section])
					head:ClearAllPoints()
					head:SetPoint("TOPLEFT", hub.frame, "TOPLEFT", x + 2, y - 1)
				end
				head.x2, head.y = x + room, y
			else
				head = nil
			end
			band:ClearAllPoints()
			band:SetPoint("TOPLEFT", hub.frame, "TOPLEFT", x, y - HEAD - LABEL_H)
			band:SetSize(wide, high)
			band.tiles, used[band] = {}, true
			for i, tile in ipairs(run) do
				band.tiles[tile] = true
				tile:ClearAllPoints()
				tile:SetSize(size, size)
				tile:SetPoint("TOPLEFT", band, "TOPLEFT", BAND_PAD + (i - 1) * (size + TILE_GAP), -BAND_PAD)
				tile:Show()
			end
			x = x + room
		end
		-- (a band left over from an earlier layout, pages since added: put away)
		for _, band in pairs(hub.bands or {}) do
			local shown = used[band] or false
			band:SetShown(shown)
			band.label:SetShown(shown)
			for _, line in ipairs(band.edges) do line:SetShown(shown) end
		end
		-- (The sections' names: a line after each out to its last band's end,
		-- none where the name is as wide; ones left from a wider layout put away.)
		for i, each in ipairs(hub.heads or {}) do
			local shown = i <= heads
			each:SetShown(shown)
			local from = each.x1 and each.x1 + each:GetStringWidth() + 8
			local lineShown = shown and from < each.x2 - 2
			each.line:SetShown(lineShown or false)
			if lineShown then
				each.line:ClearAllPoints()
				each.line:SetPoint("LEFT", hub.frame, "TOPLEFT", from, each.y - LABEL_H / 2)
				each.line:SetWidth(each.x2 - from)
			end
		end
		PaintBands(hub)
		hub.host:ClearAllPoints()
		hub.host:SetPoint("TOPLEFT", hub.frame, "TOPLEFT", 0, y - HEAD - LABEL_H - high - BELOW)
		hub.host:SetPoint("BOTTOMRIGHT")
	end

	-- Icons in rows across the page's width, the picked page filling the rest.
	local function Layout(hub)
		local width = hub.frame:GetWidth()
		if not width or width <= 0 then return end
		-- (No icon row since 2026-12-05 (menu.MakePageBar): every icon put away,
		-- the page right under the hub's top line. menu.hubIconRow: back on.)
		if not menu.hubIconRow then
			for _, tile in ipairs(hub.tiles) do tile:Hide() end
			hub.host:ClearAllPoints()
			hub.host:SetPoint("TOPLEFT", hub.frame, "TOPLEFT", 0, -BAR - BELOW)
			hub.host:SetPoint("BOTTOMRIGHT")
			return
		end
		for _, tile in ipairs(hub.tiles) do
			if tile.section then return SectionLayout(hub, width) end
		end
		-- (One icon only, Addons without Conflicts: no row at all, 2026-11-16;
		-- the page right under the search bar.)
		if #hub.tiles <= 1 then
			for _, tile in ipairs(hub.tiles) do tile:Hide() end
			hub.host:ClearAllPoints()
			hub.host:SetPoint("TOPLEFT", hub.frame, "TOPLEFT", 0, -BAR - BELOW)
			hub.host:SetPoint("BOTTOMRIGHT")
			return
		end
		local left = EDGE
		local perRow = math.max(1, math.floor((width - left - EDGE + TILE_GAP) / (TILE + TILE_GAP)))
		local column, row = 0, 0
		-- (hub.groups: a gap between groups, a thin line in it; x past the gaps so far.)
		local GROUP_GAP = 16
		local x, lastGroup, lines = 0, nil, 0
		hub.groupLines = hub.groupLines or {}
		local function Place(tile)
			if column >= perRow or (column > 0 and left + x + TILE > width - EDGE) then
				column, row, x = 0, row + 1, 0
			end
			local y = -BAR - EDGE - row * (TILE + TILE_GAP)
			if tile.group and lastGroup and tile.group ~= lastGroup and column > 0 then
				lines = lines + 1
				local line = hub.groupLines[lines]
				if not line then
					line = hub.frame:CreateTexture(nil, "ARTWORK")
					line:SetColorTexture(0.6, 0.5, 0.3, 0.5)
					line:SetWidth(1)
					hub.groupLines[lines] = line
				end
				line:ClearAllPoints()
				line:SetPoint("TOPLEFT", hub.frame, "TOPLEFT", left + x + (GROUP_GAP - TILE_GAP) / 2, y - 4)
				line:SetHeight(TILE - 8)
				line:Show()
				x = x + GROUP_GAP
			end
			lastGroup = tile.group
			tile:ClearAllPoints()
			tile:SetPoint("TOPLEFT", hub.frame, "TOPLEFT", left + x, y)
			tile:Show()
			column = column + 1
			x = x + TILE + TILE_GAP
		end
		for _, tile in ipairs(hub.tiles) do Place(tile) end
		for i = lines + 1, #hub.groupLines do hub.groupLines[i]:Hide() end
		local rows = #hub.tiles > 0 and row + 1 or 0
		hub.host:ClearAllPoints()
		hub.host:SetPoint("TOPLEFT", hub.frame, "TOPLEFT", 0,
			-BAR - EDGE - rows * (TILE + TILE_GAP) + TILE_GAP - BELOW)
		hub.host:SetPoint("BOTTOMRIGHT")
	end

	local function Light(tile, lit)
		if lit then tile.border:SetColorTexture(1, 0.82, 0, 1)
		else tile.border:SetColorTexture(0.45, 0.38, 0.2, 1) end
		tile.icon:SetDesaturated(not lit)
	end

	-- A page not built yet isn't built in a fight with the gamepad UI on
	-- (2026-12-19): a frame made with Options up has the controller's cursor
	-- refresh its buttons under our code, "Interface action failed" lines (110,
	-- run q0616). A line in its place; the page opens as the fight ends. A page
	-- shown before is shown as ever. Cost: a flag read on each pick.
	menu.held = CreateFrame("Frame")
	menu.held.hubs = {}
	ns.HeldPages = menu.held -- (listclick.lua)
	function menu.held.Back(hub)
		local tile = hub.held
		hub.held, menu.held.hubs[hub] = nil, nil
		hub.heldNote:Hide()
		Light(Lit(tile), false)
		if hub.current then
			hub.current.canvas:Show()
			Light(Lit(hub.current), true)
		end
		return tile
	end
	function menu.held.Hold(tile)
		local hub = tile.hub
		if hub.current then
			hub.current.canvas:Hide()
			Light(Lit(hub.current), false)
		end
		hub.held, menu.held.hubs[hub] = tile, true
		ns.pagesHeld = (ns.pagesHeld or 0) + 1 -- (for the test)
		Light(Lit(tile), true)
		hub.heldNote:Show()
		menu.held:RegisterEvent("PLAYER_REGEN_ENABLED")
	end

	local function Select(tile)
		-- (The Cooldown Manager's icon: its one page, Style/CooldownPage.lua, its Show in too.)
		if ns.cooldownPage and tile.english == "HUD:cdm" then tile = byName["Cooldown Manager"] or tile end
		local hub = tile.hub
		if hub.held then menu.held.Back(hub) end
		if not tile.made and InCombatLockdown() and ns.GamepadUIOn() then return menu.held.Hold(tile) end
		if hub.current == tile then return end
		local run = ns.StartPageRun(tile.english)
		local previous = hub.current
		if previous then
			if previous.canvas ~= tile.canvas then previous.canvas:Hide() end
			Light(Lit(previous), false)
		end
		hub.current = tile
		Light(Lit(tile), true)
		-- (The tab last open under each icon: its icon opens that one again
		-- (ns.LastHubTab; its left list line the first since 2026-12-11), after a reload too:
		-- db.hubLastTab, the account's. 2026-11-17. A logout forgets them:
		-- Core.lua's PLAYER_ENTERING_WORLD, 2026-11-20.)
		local db = ns.db
		if db then
			db.hubLastTab = db.hubLastTab or {}
			-- (forget: one event's or trigger's own page, its pick held only in
			-- memory: the icon's list page next time instead, 2026-11-20.)
			-- (The icon's own page saved too, 2026-12-03: an icon whose first tab isn't its own page
			-- (Nameplate Style's Quick) would open that one again after you'd picked its own.)
			db.hubLastTab[Lit(tile).english] = not tile.forget and tile.english or nil
			-- (A look picked: kept apart, under the same icon, for its Style tab (ns.PageTabs),
			-- the icon's own page picked after it not losing it. Since 2026-12-11.)
			if ns.STYLE_PAGES and ns.STYLE_PAGES[tile.english] then
				db.hubLastLook = db.hubLastLook or {}
				db.hubLastLook[Lit(tile).english] = tile.english
			end
		end
		-- (A collapsed hub's bands open and close by the page picked: laid out again.)
		if hub.collapse then Layout(hub) end
		PaintBands(hub)
		if tile.onSelect then tile.onSelect() end
		local shown = run and debugprofilestop()
		if run then run.select = shown - run.started end
		tile.canvas:Show()
		-- (Favorites.lua's star: on or off for where you are now. Icons can share
		-- a frame (the HUD's sections), shown already: its OnShow says nothing.)
		if ns.FavoriteStarsPaint then ns.FavoriteStarsPaint() end
		local painted = run and debugprofilestop()
		if run then run.show = painted - shown end
		-- (Reset page: for a page with settings of its own)
		-- (Nameplate Style's four tabs too: hidden there for a while, the user 2026-11-25 "RESET
		-- PAGE MISSING"; the mock's "remove reset features" was the editor's own Reset.)
		local resetContent = tile.resetContent or tile.canvas.content
		hub.reset:SetShown(menu.hubIconRow and pageKeys[resetContent] ~= nil or false)
		hub.resetContent = pageKeys[resetContent] ~= nil and resetContent or nil -- (the page menu's)
		if hub.bar then hub.bar.Paint() end
		if ns.PaintPageSwitches then ns.PaintPageSwitches() end -- (its off card)
		if run then run.switches = debugprofilestop() - painted end
		ns.EndPageRun(run)
		-- (Its line in the left list lit, its groups open: menu.MarkLine.)
		if menu.MarkLine then menu.MarkLine(hub.name, tile.english, tile.tabOf) end
		if ns.PadRescan then ns.PadRescan() end -- (the cursor's list, Skin.lua)
		tile.made = true
	end
	menu.held:SetScript("OnEvent", function(self)
		self:UnregisterEvent("PLAYER_REGEN_ENABLED")
		for hub in pairs(self.hubs) do -- (cleared as we go: allowed for the key at hand)
			local tile = menu.held.Back(hub)
			if hub.frame:IsVisible() then Select(tile) end
		end
	end)

	-- An icon's first tab: its Show in list's (icon.showIn, ns.ShowInTabs) first under it, the
	-- user 2026-12-03: Style > Nameplates in the left list opened Default, Quick is first. Else
	-- the icon's own page. (The left list's lines and the path's hub step open this one, the user
	-- 2026-12-11: Action Bars opened on Style, the tab last open there. One small list per click.)
	function ns.FirstHubTab(icon)
		if icon.showIn and ns.ShowInTabs then
			for _, each in ipairs(ns.ShowInTabs(icon.showIn)) do
				local first = byName[each[2]]
				if first and Lit(first) == icon then return first end
			end
		end
		return icon
	end
	-- An icon's first tab picked, and the page's own rows of tabs (ns.PageTabsBelow:
	-- Shoulder Cam's) at their first too: the left list's lines and the path's hub step.
	function ns.OpenFirstTabs(icon)
		local tab = ns.FirstHubTab(icon)
		Select(tab)
		if tab.hub.held == tab then return end -- (not built in this fight)
		local rows = tab.canvas and tab.canvas.content and tab.canvas.content.firstTabs
		for i = 1, rows and #rows or 0 do rows[i]() end
	end
	-- The tab last open under an icon (db.hubLastTab, Select), or its first tab
	-- (ns.FirstHubTab); a saved tab no longer under it (renamed, moved) ignored.
	-- (The icon row's click: the left list's lines open the first tab.)
	function ns.LastHubTab(icon)
		local saved = ns.db and ns.db.hubLastTab and ns.db.hubLastTab[icon.english]
		local tab = saved and byName[saved]
		if tab and Lit(tab) == icon then return tab end
		return ns.FirstHubTab(icon)
	end

	-- (made when its first page comes, so it's listed where that page would be)
	local function CreateHub(hub)
		-- (hub.under: listed under that hub, made first, not under Cinematic.
		-- Its place in the list: menu.order.)
		local parentHub
		for _, each in ipairs(HUBS) do
			if each.name == hub.under then parentHub = each end
		end
		if parentHub and not parentHub.frame then CreateHub(parentHub) end
		local frame = CreateFrame("Frame")
		frame.name = L[hub.label or hub.name]
		frame.parent = parentHub and L[parentHub.label or parentHub.name] or "Cinematic"
		hub.frame, hub.tiles = frame, {}
		-- (its master, Enable Cameras: kept by Reset page as a page switch is)
		if hub.master then
			ns.resetKeepsSwitches = ns.resetKeepsSwitches or {}
			ns.resetKeepsSwitches[hub.master] = true
		end
		hub.host = CreateFrame("Frame", nil, frame)
		hub.host:SetPoint("TOPLEFT", 0, -EDGE)
		hub.host:SetPoint("BOTTOMRIGHT")
		-- (In a page's place while it waits for the fight's end, menu.held: made now, out of the fight.)
		hub.heldNote = hub.host:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		hub.heldNote:SetPoint("TOP", 0, -40)
		hub.heldNote:SetText(L["This page opens when the fight ends."])
		hub.heldNote:Hide()
		-- A line between the icons and the page, for its content to scroll under.
		local divider = frame:CreateTexture(nil, "ARTWORK")
		divider:SetHeight(1)
		divider:SetPoint("BOTTOMLEFT", hub.host, "TOPLEFT", EDGE, 0)
		divider:SetPoint("BOTTOMRIGHT", hub.host, "TOPRIGHT", -EDGE, 0)
		divider:SetColorTexture(0.45, 0.38, 0.2, 0.8)
		-- Reset page (the page shown), and left of it a search box for all its pages.
		local reset = ns.PanelButton(frame)
		reset:SetSize(100, 22)
		reset:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -8, -8)
		reset:SetText(L["Reset page"])
		Tooltip(reset, L["Puts this page's settings back to your profile's values."])
		reset:SetScript("OnClick", function()
			if hub.current then
				ns.ShowPopup("CINEMATIC_RESET_PAGE", nil, nil,
					hub.current.resetContent or hub.current.canvas.content)
			end
		end)
		hub.reset = reset
		-- (hub.note: { a line, the page it opens }: in the bar at the top left,
		-- where a page used to be. Colored on hover, not refonted: Cyrillic.)
		-- (Since 2026-12-05 the last entry of the hub's list in its path.)
		if hub.note and menu.hubIconRow then
			local note = CreateFrame("Button", nil, frame)
			note.text = note:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
			note.text:SetPoint("LEFT")
			note.text:SetText(L[hub.note[1]])
			note:SetSize(note.text:GetStringWidth() + 4, 18)
			note:SetPoint("LEFT", frame, "TOPLEFT", EDGE + 4, -19)
			note:SetScript("OnClick", function() ns.OpenOptions(hub.note[2]) end)
			note:SetScript("OnEnter", function() note.text:SetTextColor(1, 0.82, 0) end)
			note:SetScript("OnLeave", function() note.text:SetTextColor(0.5, 0.5, 0.5) end)
		end
		hub.searchPages = {}
		local box = CreateSearch(frame, frame, hub.searchPages)
		box:SetPoint("RIGHT", reset, "LEFT", -12, 0)
		-- (A Style preview held over the icons as you scroll stops left of it.)
		frame.hubSearch = box
		if ns.AddFavoriteStar then ns.AddFavoriteStar(box) end -- (Favorites.lua: left of it)
		-- (The hub's top line: its path, search icon and page menu, 2026-12-05.)
		if not menu.hubIconRow then
			reset:Hide()
			hub.bar = menu.MakePageBar(frame, box, { anchor = { "TOPRIGHT", frame, "TOPRIGHT", -8, -8 },
				left = EDGE + 4, top = -19,
				reset = function() return hub.current and hub.resetContent end,
				path = function() return menu.HubPath(hub) end, holder = true,
				switchPage = function() return menu.NamedPage(hub) end,
				content = function() return hub.current and hub.current.canvas and hub.current.canvas.content end })
			frame.pageBar = hub.bar -- (the tests')
		end
		frame:SetScript("OnSizeChanged", function() Layout(hub) end)
		frame:SetScript("OnShow", function()
			Layout(hub)
			if not hub.current and hub.tiles[1] then Select(hub.tiles[1]) end
			ns.PaintPageSwitches()
		end)
		frame:Hide()
		-- (the hub it's under starts collapsed in the list: Wheels hidden till it's opened)
		menu.Add(hub.name, frame, L[hub.label or hub.name], parentHub and parentHub.name)
	end

	-- A tile's page switch (its hidden Enable Page: RegisterPageSwitch), or nil.
	-- A page with none in a hub with a master (hub.master: Enable Cameras)
	-- follows that: Off on its icon with it, nothing to flip.
	-- A group's icon (Timers) flips the group's master instead (asIcon: the
	-- icon itself, its dot, tooltip and right-click); on its tabs' pages the
	-- master stands in while it's off, so the off card turns it back on.
	local groupSwitches = {}
	local function GroupSwitch(tile)
		local english = tile.tabOf or tile.english
		for _, group in ipairs(PAGE_GROUPS) do
			if group.master and group.have and #group.have > 1 and group.have[1][1] == english then
				local switch = groupSwitches[group.master]
				if not switch then
					local check = CreateFrame("CheckButton", nil, tile.hub.frame)
					check:Hide()
					check:SetScript("OnClick", function(self)
						KeyPut(group.master, self:GetChecked() and true or false)
						Refresh()
					end)
					switch = { key = group.master, check = check, name = group.label }
					groupSwitches[group.master] = switch
				end
				return switch
			end
		end
	end
	local function TileSwitch(tile, asIcon)
		if tile.noSwitch or (asIcon and tile.noDot) then return nil end
		local group = GroupSwitch(tile)
		if group and (asIcon or ns.GetDB()[group.key] == false) then return group end
		local switch = tile.switchFrame and pageSwitches[tile.switchFrame]
			or pageSwitches[tile.resetContent or tile.canvas.content or false]
		if switch and switch.check then return ns.PageSwitchNow(switch) end
		if tile.hub.master then
			tile.follows = tile.follows or { key = tile.hub.master, follows = true }
			return tile.follows
		end
	end
	-- Whether a page's switch is on, and true second if it's off with the one
	-- it's under (a vision's with Enable Visions): then it can't be flipped.
	-- Why a held switch is off: a look's feature (Core.lua's LOOK_FEATURE), or the
	-- General page's (Enable Style, Enable Visions...). (Asked only for a held one.)
	local function HeldLine(key)
		-- (Enable Style off says so first: with the feature off too, turning the page
		-- on left the look greyed by it. Checkup 2026-12-11.)
		local db = ns.GetDB()
		if db and db.styleGeneral == false and key and ns.UnderStyle(key) then return L["Off with the General page's switch."] end
		-- (The Auto Cams pages under their own switch, 2026-12-18: Enable Cameras off says its own first.)
		if db and db.cameraAuto == false and db.cameraModes ~= false and ns.PageSwitchOf(key or "") == "cameraAuto" then
			return L["Off with the Auto Cams switch."]
		end
		return key and ns.FeatureHeldOff(key) and L["Off with this page's switch."] or L["Off with the General page's switch."]
	end
	ns.HeldSwitchLine = HeldLine
	local function SwitchState(switch)
		if switch.follows then
			local on = ns.GetDB()[switch.key] ~= false
			return on, not on
		end
		if ns.MasterOff(switch.key) then return false, true end
		return KeyGet(switch.key) and true or false
	end
	-- Flips a page's switch as a click on its box would.
	local function FlipSwitch(switch)
		local on, held = SwitchState(switch)
		if held or switch.follows then return end
		switch.check:SetChecked(not on)
		switch.check:GetScript("OnClick")(switch.check, "LeftButton")
		if PlaySound and SOUNDKIT then
			PlaySound(on and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
		end
	end
	-- Its line on a tooltip: on or off, and what a right-click does.
	local function SwitchLine(switch)
		local on, held = SwitchState(switch)
		if held then
			GameTooltip:AddLine(HeldLine(switch.key), 1, 0.25, 0.25, true)
		elseif switch.follows then
			return
		elseif on then
			GameTooltip:AddLine(L["On. Right-click to turn this page off."], 0.25, 1, 0.25, true)
		else
			GameTooltip:AddLine(L["Off. Right-click to turn this page on."], 1, 0.25, 0.25, true)
		end
	end
	-- A page's on/off dot in its icon's corner (green on, red off; none for a
	-- page without a switch), and the icon darkened while it's off.
	local function PaintSwitch(tile)
		local switch = TileSwitch(tile, true)
		-- (An icon whose sub-tabs each have a switch (Unit Frames'): its dot
		-- on while any of them is, as its Show tab's right-click has it.
		-- 2026-11-17: it had no dot and no right-click, the only one.)
		local group = tile.groupSwitches and #tile.groupSwitches > 0
		if group then switch = tile.groupSwitches[1] end
		if not switch and not tile.switchDot then return end
		if not tile.switchDot then
			tile.offMark = tile:CreateTexture(nil, "OVERLAY")
			tile.offMark:SetAllPoints(tile.icon)
			tile.offMark:SetColorTexture(0, 0, 0, 0.55)
			tile.switchDot = tile:CreateTexture(nil, "OVERLAY", nil, 7)
			tile.switchDot:SetSize(12, 12)
			tile.switchDot:SetPoint("BOTTOMRIGHT", tile.icon, "BOTTOMRIGHT", 1, -1)
		end
		local off = switch and not SwitchState(switch) or false
		if group then off = ns.PageSwitchOff(tile.english) and true or false end
		tile.offMark:SetShown(off)
		tile.switchDot:SetShown(switch ~= nil)
		tile.switchDot:SetTexture(off and "Interface\\COMMON\\Indicator-Red" or "Interface\\COMMON\\Indicator-Green")
	end
	-- The switch with a box behind one (a page following its hub's master:
	-- the master's own, Enable Cameras on the Scenes page), or nil.
	local function BoxSwitch(switch)
		if switch.check then return switch end
		for _, each in pairs(pageSwitches) do
			if each.key == switch.key and each.check then return each end
		end
	end
	-- A card over a page that's off, its settings out of sight: its icon, "<page>
	-- is off" and a Turn on button (none while it's off with the General
	-- page's switch, just why).
	local function CreateOffCard(hub)
		local card = CreateFrame("Frame", nil, hub.host)
		card:SetAllPoints(hub.host)
		card:SetFrameLevel(hub.host:GetFrameLevel() + 500)
		card:EnableMouse(true) -- (the faded settings under it not clickable or scrolled)
		card:EnableMouseWheel(true)
		card:SetScript("OnMouseWheel", function() end)
		local box = CreateFrame("Frame", nil, card)
		-- (one slim row: icon, what's off, the button on the right; a dim red tint)
		box:SetPoint("TOPLEFT", 16, -16)
		box:SetPoint("TOPRIGHT", -16, -16)
		local edge = box:CreateTexture(nil, "BACKGROUND")
		edge:SetAllPoints()
		edge:SetColorTexture(0.55, 0.16, 0.12, 0.7)
		local bg = box:CreateTexture(nil, "BORDER")
		bg:SetPoint("TOPLEFT", 1, -1)
		bg:SetPoint("BOTTOMRIGHT", -1, 1)
		bg:SetColorTexture(0.16, 0.04, 0.03, 0.85)
		card.edge, card.bg = edge, bg -- (blue for the game's own option off: PaintOffCard)
		card.icon = box:CreateTexture(nil, "ARTWORK")
		card.icon:SetSize(32, 32)
		card.icon:SetPoint("LEFT", 12, 0)
		card.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		card.icon:SetDesaturated(true)
		card.button = ns.PanelButton(box)
		card.button:SetSize(150, 24)
		card.button:SetPoint("RIGHT", -12, 0)
		card.title = box:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		card.title:SetPoint("TOPLEFT", card.icon, "TOPRIGHT", 10, -1)
		card.title:SetPoint("RIGHT", card.button, "LEFT", -12, 0)
		card.title:SetJustifyH("LEFT")
		card.text = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		card.text:SetPoint("TOPLEFT", card.title, "BOTTOMLEFT", 0, -3)
		card.text:SetPoint("RIGHT", card.button, "LEFT", -12, 0)
		card.text:SetJustifyH("LEFT")
		card.button:SetScript("OnClick", function(self)
			if self.cvar then
				-- (A game option: turned on as its own box does. Not one a fight
				-- protects while one's on (the Personal Resource Display's: a
				-- blocked action a click, till 2026-12-12). Still off after:
				-- the card says so. Tools/offline/offcardfight.lua)
				-- Asks first (ns.AskGameSetting, the Respect boxes' warning): the write
				-- and the repaint run on Accept only; Cancel leaves the card as it is.
				local cvar, game = self.cvar, card.gameName
				ns.AskGameSetting(L["This turns the game's %s on, in the game's own options, for all your characters. You can change it back here or there."]
					:format(game or cvar), function()
					if not ns.CVarFightStops(cvar) then pcall(SetCVar, cvar, "1") end
					card.failed = GetCVar(cvar) == "0" and cvar or nil
					ns.PaintPageSwitches()
				end)
				return
			elseif self.switch then
				FlipSwitch(self.switch)
			end
			ns.PaintPageSwitches()
		end)
		-- (A part's General page off (Style, Camera, Atmosphere...): no Load box
		-- on the card since 2026-12-06: the top line's Load button stays up over
		-- it, the one button, the user's "all the same".)
		card.box = box
		hub.offCard = card
		return card
	end
	-- A page's switch, and whether it's on as its off card goes by.
	-- (Off only as its part's left out, Modules.lua: that part's General page,
	-- the one left, with its Load box. No card over it: Camera > General
	-- showed "General is off" and hid the box, 2026-11-22.)
	local function PageOnForCard(tile)
		local switch = tile and TileSwitch(tile)
		local pageOn = not switch or SwitchState(switch)
		if not pageOn and switch and switch.key and ns.LEFT_OUT_SWITCHES and ns.LEFT_OUT_SWITCHES[switch.key] then
			pageOn = true
		end
		-- (One that shows itself while off, paler, its switch in the top line: Cursor's. Held by another's: the card.)
		if not pageOn and tile.canvas.content and tile.canvas.content.showsOff and not select(2, SwitchState(switch)) then pageOn = true end
		return switch, pageOn
	end
	-- (Whether a page shows its off card in place of itself, by its English
	-- name; nil: no such page. Tools/offline/modules.lua, /cine debug loadparts.)
	-- (Name Style's, 2026-12-10: its warning popup's words, as the card
	-- stands where the page's own note would be. English: L[] as painted.)
	local OFF_CARD_LINES = {
		["Name Style"] = "While it's off, names over heads use the game's own text: no name colors or styled guild lines, and in CineMode their size changes with distance.",
	}
	function ns.PageOffCardWanted(name)
		local tile = byName[name]
		if not tile then return nil end
		local _, on = PageOnForCard(tile)
		return not on
	end
	local function PaintOffCard(hub)
		local card, tile = hub.offCard, hub.current
		-- (the page it faded last time back, whichever shows now, its tabs too)
		local function KeepTabs(tabs, keep)
			if not (tabs and tabs.panel.SetIgnoreParentAlpha) then return end
			tabs.panel:SetIgnoreParentAlpha(keep)
			if tabs.extra then tabs.extra:SetIgnoreParentAlpha(keep) end -- (two rows: the first's line, ns.PageTabs)
			for _, tab in ipairs(tabs.frames) do tab:SetIgnoreParentAlpha(keep) end
		end
		if card and card.faded then
			card.faded:SetAlpha(1)
			KeepTabs(card.faded.content and card.faded.content.pageTabs, false)
			card.faded = nil
		end
		local switch, pageOn = PageOnForCard(tile)
		-- (The page on, but the game's own option it needs off: ns.GAME_OPTION_PAGES.)
		local game = pageOn and tile and ns.GAME_OPTION_PAGES[tile.english]
		if game and GetCVar(game.cvar) ~= "0" then game = nil end
		if pageOn and not game then
			if card then
				card:Hide()
				card.failed = nil
			end
			return
		end
		card = card or CreateOffCard(hub)
		card.icon:SetTexture(tile.icon:GetTexture())
		-- (Red: our page's switch off. Blue: the game's own option off, so the
		-- two don't look alike. 2026-11-17.)
		if game then
			card.edge:SetColorTexture(0.16, 0.38, 0.66, 0.7)
			card.bg:SetColorTexture(0.03, 0.08, 0.17, 0.85)
		else
			card.edge:SetColorTexture(0.55, 0.16, 0.12, 0.7)
			card.bg:SetColorTexture(0.16, 0.04, 0.03, 0.85)
		end
		if game then
			local name = L[game.name]
			card.title:SetText("|cff5ab4ff" .. L["The game's %s is off"]:format(name) .. "|r")
			card.text:SetText(card.failed == game.cvar and L["Couldn't turn it on right now; try again after the fight."]
				or L["Turn it on to see and change its settings."])
			card.button:SetText(L["Turn on %s"]:format(name))
			card.button.switch, card.button.cvar = nil, game.cvar
			card.gameName = name -- (the box's words: the click asks first)
		end
		local box = not game and BoxSwitch(switch)
		local stuck = not game and (not box or select(2, SwitchState(box)))
		if not game then
			card.button.cvar = nil
			local name = L[tile.switchLabel or switch.name or tile.label or tile.english]
			card.title:SetText("|cffff5a40" .. L["%s is off"]:format(name) .. "|r")
			-- (A page whose being off costs more than its own look says what:
			-- OFF_CARD_LINES, by its English name, after the usual line.)
			local line = stuck and HeldLine(box and box.key)
				or L["Turn it on to see and change its settings."]
			local more = OFF_CARD_LINES[tile.english]
			card.text:SetText(more and (line .. " " .. L[more]) or line)
			card.button:SetText(L["Turn on %s"]:format(name))
		end
		-- (as wide as its words: Turn on Combat Text Style ran past its edges)
		local words = card.button:GetFontString()
		local textW = words and words:GetStringWidth()
		card.button:SetWidth(math.max(150, (type(textW) == "number" and textW or 0) + 24))
		card.button.switch = box
		card.button:SetShown(not stuck)
		local height = math.max(32, card.title:GetStringHeight() + 3 + card.text:GetStringHeight()) + 20
		card.button:ClearAllPoints()
		card.button:SetPoint("RIGHT", -12, 0)
		ns.offCardBox = card.box -- (the tests': the card as it shows)
		ns.offCardText = card.text -- (its line: Tools/offline/namesoffwarning.lua)
		card.box:SetHeight(height)
		-- A page split into tabs (HUD, Gamepad, Cursor) keeps them over the
		-- card, still clickable, so the other tabs' pages are a click away.
		local tabs = tile.canvas.content and tile.canvas.content.pageTabs
		card:ClearAllPoints()
		card:SetPoint("BOTTOMRIGHT", hub.host)
		if tabs and tabs.panel.SetIgnoreParentAlpha and tile.canvas.content.mockChrome then
			-- (Nameplate Style's tabs: their framed panel stays up, so the card inside it, clear
			-- of its edges; flush against them it didn't fit, the user 2026-11-25.)
			if tile.canvas.scroll then tile.canvas.scroll:SetVerticalScroll(0) end
			card:ClearAllPoints()
			card:SetPoint("TOPLEFT", tabs.panel, "TOPLEFT", 10, -10)
			card:SetPoint("BOTTOMRIGHT", tabs.panel, "BOTTOMRIGHT", -10, 10)
			KeepTabs(tabs, true)
		elseif tabs and tabs.panel.SetIgnoreParentAlpha then
			if tile.canvas.scroll then tile.canvas.scroll:SetVerticalScroll(0) end
			-- (tabs.height: two rows of them, the Style hub's Themes tab.)
			card:SetPoint("TOPLEFT", hub.host, "TOPLEFT", 0, -(tabs.height or (ns.FOLDER_TAB_HEIGHT + 22)))
			KeepTabs(tabs, true)
		else
			card:SetPoint("TOPLEFT", hub.host)
		end
		tile.canvas:SetAlpha(0)
		card.faded = tile.canvas
		card:Show()
	end
	function ns.PaintPageSwitches()
		if not ns.GetDB() then return end
		for _, hub in ipairs(HUBS) do
			for _, tile in ipairs(hub.tiles or {}) do PaintSwitch(tile) end
			if hub.bar and hub.frame:IsVisible() then hub.bar.PaintSwitch() end
			if hub.host then PaintOffCard(hub) end
		end
	end
	-- Pages that need one of the game's own options on (2026-11-17): with it
	-- off they do nothing, so the off card covers them ("The game's ... is
	-- off") with a button that turns it on. A client without the option
	-- (GetCVar nil): the page as ever.
	ns.GAME_OPTION_PAGES = {}
	local CDM_OPTION = { cvar = "cooldownViewerEnabled", name = "Cooldown Manager" }
	local PRD_OPTION = { cvar = "nameplateShowSelf", name = "Personal Resource Display" }
	-- (HUD:cdm: the Cooldown Manager icon's Show tab, its own since 2026-11-17.)
	for _, page in ipairs({ "Cooldown Manager", "HUD:cdm" }) do ns.GAME_OPTION_PAGES[page] = CDM_OPTION end
	for _, page in ipairs({ "HUD:prd", "Personal Style" }) do ns.GAME_OPTION_PAGES[page] = PRD_OPTION end
	-- (Damage Vision reads the game's damage meter: off, it counts nothing. Not on Forever, where
	-- it counts anyway and other meters turn it off: no card and no box there, B110.)
	if not ns.isForever then
		ns.GAME_OPTION_PAGES["Damage Vision"] = { cvar = "damageMeterEnabled", name = "Damage Meter" }
	end
	-- (The pages whose Show tab has the framed "Your game options" box to turn it off again,
	-- ns.GameOptionFrame, 2026-12-18.)
	ns.GAME_OPTION_SHOW = { ["HUD:prd"] = true, ["HUD:cdm"] = true, ["Damage Vision"] = true }
	-- (Turned on or off in the game's options, or by a profile, while a page shows.)
	local optionWatch = CreateFrame("Frame")
	optionWatch:RegisterEvent("CVAR_UPDATE")
	optionWatch:SetScript("OnEvent", function(_, _, name)
		if type(name) ~= "string" then return end
		name = name:lower()
		if name == "cooldownviewerenabled" or name == "nameplateshowself" or name == "damagemeterenabled" then ns.PaintPageSwitches() end
	end)

	local function CreateTile(hub, canvas, english, iconFile, label)
		local tile = CreateFrame("Button", nil, hub.frame)
		tile.hub, tile.canvas = hub, canvas
		tile.english, tile.label = english, label -- (its name on the off card)
		tile:SetSize(TILE, TILE)
		tile.border = tile:CreateTexture(nil, "BACKGROUND")
		tile.border:SetAllPoints()
		tile.border:SetColorTexture(0.45, 0.38, 0.2, 1)
		local bg = tile:CreateTexture(nil, "BORDER")
		bg:SetPoint("TOPLEFT", 1, -1)
		bg:SetPoint("BOTTOMRIGHT", -1, 1)
		bg:SetColorTexture(0.06, 0.05, 0.04, 0.95)
		local icon = tile:CreateTexture(nil, "ARTWORK")
		icon:SetPoint("TOPLEFT", 2, -2)
		icon:SetPoint("BOTTOMRIGHT", -2, 2)
		-- (iconFile can be a function: picked again each time it shows)
		local function Paint()
			icon:SetTexture(type(iconFile) == "function" and iconFile() or iconFile)
		end
		Paint()
		tile:SetScript("OnShow", Paint)
		icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		icon:SetDesaturated(true) -- (in colour once picked)
		tile.icon = icon
		local hl = tile:CreateTexture(nil, "HIGHLIGHT")
		hl:SetAllPoints(icon)
		hl:SetColorTexture(1, 1, 1, 0.15)
		-- Its page's name on mouseover.
		tile:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
			local own = ns.TILE_TOOLTIPS and ns.TILE_TOOLTIPS[english] -- (a page's own: Tele Vision's)
			local shown = L[own or label or english]
			GameTooltip:SetText(WIP_PAGES[english] and shown .. " " .. L["(WIP)"] or shown, 1, 0.82, 0)
			if self.dev then
				GameTooltip:AddLine("(dev only)", 1, 0.25, 0.25)
			end
			local switch = TileSwitch(self, true)
			if self.groupSwitches and #self.groupSwitches > 0 then
				ns.PageSwitchTip(self, self.english)
			elseif switch then
				SwitchLine(switch)
			end
			GameTooltip:Show()
		end)
		tile:SetScript("OnLeave", function() GameTooltip:Hide() end)
		-- (Right-click: its page's switch flipped, the page left as it is.)
		tile:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		tile:SetScript("OnClick", function(self, button)
			if button ~= "RightButton" then return Select(ns.LastHubTab(self)) end
			-- (Unit Frames': all its tabs' switches off, or all on: ns.FlipPageSwitch.)
			if self.groupSwitches and #self.groupSwitches > 0 then
				ns.FlipPageSwitch(self.english)
				PaintSwitch(self)
				if GameTooltip:IsOwned(self) then self:GetScript("OnEnter")(self) end
				return
			end
			local switch = TileSwitch(self, true)
			if not switch then return end
			FlipSwitch(switch)
			if GameTooltip:IsOwned(self) then self:GetScript("OnEnter")(self) end
		end)
		return tile
	end

	function HubAdd(canvas, name, searchPage)
		PageGroups()
		for _, hub in ipairs(HUBS) do
			for order, page in ipairs(hub.pages) do
				local english = page[1]
				if name == english or name == L[english] then
					-- (Where it is, for a Look box's title: Interface > Style > HUD > Unit Frames.)
					local under
					for _, each in ipairs(HUBS) do
						if each.name == hub.under then under = each.label or each.name end
					end
					local path = {}
					for _, step in ipairs({ under or false, hub.label or hub.name, page.section or false, page.sub or false,
							page.label or english }) do
						if step then path[#path + 1] = L[step] end
					end
					canvas.hubPath = path
					if not hub.frame then CreateHub(hub) end
					canvas:SetParent(hub.host)
					canvas:ClearAllPoints()
					canvas:SetAllPoints(hub.host)
					canvas:Hide()
					-- An icon for the page, or one for each of its tabs (canvas.hubTabs:
					-- { name, icon, onSelect, resetContent, setSelect, section }, sharing the page).
					local icon = type(page[2]) == "function" and page[2]() or page[2]
					local tabs = canvas.hubTabs or { { name = english, icon = icon, label = page.label, noSwitch = page.noSwitch } }
					for i, tab in ipairs(tabs) do
						local tile = CreateTile(hub, canvas, tab.name, tab.icon, tab.label)
						tile.order = order + i / 100
						if not menu.hubIconRow then tile:Hide() end -- (no icon row: menu.MakePageBar)
						-- (tab.before: listed right before that page of the hub, in its band:
						-- the HUD page's sections, each with its frame's pages.)
						for at, each in ipairs(tab.before and hub.pages or {}) do
							if each[1] == tab.before then tile.order = at - 0.5 + i / 1000 end
						end
						-- (tab.last: after all the hub's pages.)
						if tab.last then tile.order = #hub.pages + 1 + i / 1000 end
						-- (hub.plain: one row, no bands; the band kept for the left list's lines and the tour)
						tile.band = tab.section or page.section
						tile.section = not hub.plain and tile.band or nil
						tile.sub = tile.band and (tab.sub or page.sub) or nil -- (its group in its band: the Style hub's)
						tile.onSelect, tile.resetContent = tab.onSelect, tab.resetContent
						-- (noDot: no switch on its icon, its page's under another's;
						-- switchLabel: the name its off card gives that switch.)
						tile.noDot, tile.switchLabel = tab.noDot, tab.switchLabel or page.switchLabel
						tile.folded = page.folded -- (opened from its band's own page: not in the hub's lists)
						tile.noSwitch = tab.noSwitch -- (none at all, not its page's: no off card)
					-- (switchFrame: a part of a shared page with a switch of its own,
					-- registered on that frame: a HUD section's, a links tab's.)
					tile.switchFrame = tab.switchFrame
					-- (groupFrames: its sub-tabs' switch frames, one each: ns.FlipPageSwitch)
					if tab.groupFrames then
						tile.groupSwitches = {}
						for _, frame in ipairs(tab.groupFrames) do
							if pageSwitches[frame] then tile.groupSwitches[#tile.groupSwitches + 1] = pageSwitches[frame] end
						end
					end
						tile.showIn = tab.showIn -- (its Show in list's key: ns.HubOverview's tabs)
						tile.look, tile.lookTabs = page.look, page.lookTabs
						tile.forget = page.forget -- (one item's page: not saved as the last tab, Select)
						if (page.dev or tab.dev) and tile.CreateLine then
							-- (A red X over the icon: dev copy only.)
							tile.dev = true
							for _, corners in ipairs({ { "TOPLEFT", "BOTTOMRIGHT" }, { "TOPRIGHT", "BOTTOMLEFT" } }) do
								local line = tile:CreateLine(nil, "OVERLAY")
								line:SetThickness(3)
								line:SetColorTexture(1, 0.15, 0.15, 0.9)
								line:SetStartPoint(corners[1], tile.icon, 0, 0)
								line:SetEndPoint(corners[2], tile.icon, 0, 0)
							end
						end
						if tab.setSelect then
							tab.setSelect(function() Select(tile) end)
						end
						if tab.tabOf or page.tabOf then -- (tab.tabOf: one of a page's icons only)
							tile.tabOf = tab.tabOf or page.tabOf
							tile:Hide()
						else
							hub.tiles[#hub.tiles + 1] = tile
						end
						if i == 1 then
							byName[name], byName[english] = tile, tile
						end
						-- (tab.own: opened by its own name too, ns.OpenOptions("HUD:raid").)
						if tab.own then byName[tab.name] = tile end
					end
					-- (hub.groups: each icon in its group, the groups in their order.)
					local groups = hub.groups
					if groups then
						for _, each in ipairs(hub.tiles) do
							-- (false: in no group, first, a band of its own: the General icon)
						each.group = groups[each.english]
						if each.group == nil then each.group = groups.other end
						each.group = each.group or nil
							each.band = each.group
						each.section = each.group -- (its colored band, as other hubs' sections: SectionLayout)
							for rank, name in ipairs(groups.order) do
								if name == each.group then each.groupRank = rank end
							end
						end
					end
					table.sort(hub.tiles, function(a, b)
						if (a.groupRank or 0) ~= (b.groupRank or 0) then return (a.groupRank or 0) < (b.groupRank or 0) end
						return a.order < b.order
					end)
					-- (its search: the hub's box; its Reset page: the hub's)
					searchPage.order = order
					hub.searchPages[#hub.searchPages + 1] = searchPage
					table.sort(hub.searchPages, function(a, b) return a.order < b.order end)
					if canvas.resetButton then
						canvas.resetButton:HookScript("OnShow", canvas.resetButton.Hide)
						canvas.resetButton:Hide()
					end
					return true
				end
			end
		end
		return false
	end

	-- Whether a hub has a page by that name (the dev build's Demo Hub tours).
	function ns.IsHubPage(name)
		return byName[name] ~= nil
	end

	-- A hub shown inside the Cinematic page (menu.inPage: Style, no line of its
	-- own since 2026-12-09, the user: "remove style from the left nav since we
	-- have it in this general tab"): its frame lent to holder under the page's
	-- tabs, at the page picked (tile) or the one it had. menu.HubFrameOut hands it back. Per open, no tables but kept.
	function menu.HubFrameInto(hubName, holder, tile)
		local hub
		for _, each in ipairs(HUBS) do
			if each.name == hubName then hub = each break end
		end
		local hubFrame = hub and hub.frame
		if not hubFrame then return false end
		if hub.heldBy and hub.heldBy ~= holder then
			local onHide = hub.heldBy:GetScript("OnHide")
			if onHide then onHide(hub.heldBy) end
		end
		hub.heldBy = holder
		if hubFrame:GetParent() ~= holder then
			hubFrame:SetParent(holder)
			hubFrame:ClearAllPoints()
			hubFrame:SetAllPoints(holder)
		end
		hubFrame:Show()
		if tile then Select(tile) elseif not hub.current and hub.tiles[1] then Select(hub.tiles[1]) end
		return true
	end
	function menu.HubFrameOut(hubName, holder)
		for _, hub in ipairs(HUBS) do
			if hub.name == hubName then
				if hub.heldBy == holder then hub.heldBy = nil end
				if hub.frame and hub.frame:GetParent() == holder then hub.frame:Hide() end
				return
			end
		end
	end
	-- A line clicked opens its page again (2026-12-06, the user: Addons >
	-- Loaded, then Addons clicked, and Loaded stayed): after the game's own
	-- click, the hub's first icon picked, at the first tab under it
	-- (ns.FirstHubTab; menu.PaintArrows' PostClick hook, after the game's OnClick).
	-- A hub's own line picked again showed whatever icon was picked last (its
	-- OnShow picks the first only while none is). Per click, a walk of the
	-- lines (~100), no tables.
	function menu.OpenLineDefault(category)
		for key, each in pairs(subpages) do
			if each == category then
				local tile
				for _, hub in ipairs(HUBS) do
					if hub.name == key and hub.tiles then tile = hub.tiles[1] end
				end
				if tile then ns.OpenFirstTabs(tile) end
				return tile
			end
		end
	end
	-- A band's own page: only Camera > Auto Cams (ns.MakeAutoCamsPage), an icon of the hub never shown (not in
	-- hub.tiles), opened by its row on the Camera page, ns.OpenOptions(id) and search. Its id "<hub>/<band>".
	-- (Every band had one, and a line in the left list with its pages' under it, 2026-11-16 to 2026-12-26: an area's
	-- page is its one list now, no groups there or in the left list (Tools/overview-one-page-plan.md). An old id, a
	-- favorite's, opens the area's page.)
	ns.bandPages = {}
	function ns.AddBandPages(hubName)
		for _, hub in ipairs(HUBS) do
			if hub.name == hubName and hub.frame then
				local hubLabel = L[hub.label or hub.name]
				local function Add(id, band, icon)
					local canvas = ns.MakeAutoCamsPage()
					if not canvas then return end
					canvas:SetParent(hub.host)
					canvas:ClearAllPoints()
					canvas:SetAllPoints(hub.host)
					canvas:Hide()
					canvas.name, canvas.pageName = hubLabel, id
					ns.WatchSettingsCanvas(canvas)
					local tile = CreateTile(hub, canvas, id, icon, ns.BandLabel(band))
					tile:Hide()
					tile.order = #hub.pages + 1
					tile.band, tile.section = band, band
					tile.noSwitch, tile.noDot, tile.bandPage = true, true, true
					byName[id] = tile
					ns.bandPages[id] = true
					ns.settingsCanvases = ns.settingsCanvases or {}
					ns.settingsCanvases[id] = canvas
					-- (Found by its path, as the top line reads it: Camera > Auto Cams.)
					local searchPage = { name = hubLabel .. " > " .. ns.BandLabel(band), key = id, canvas = canvas, order = tile.order }
					searchPages[#searchPages + 1] = searchPage
					hub.searchPages[#hub.searchPages + 1] = searchPage
				end
				for _, tile in ipairs(hub.tiles) do
					local band = tile.band or tile.section
					local id = band and hub.name .. "/" .. band
					if id and not byName[id] then
						if ns.BAND_SWITCH[id] then Add(id, band, tile.icon and tile.icon:GetTexture()) end
						byName[id] = byName[id] or hub.tiles[1]
					end
				end
			end
		end
	end

	-- A hub page's own tabs (tabOf it in HUBS), as { label, page } each, in
	-- order (the hubs' General pages' chips). forCards: only pages this
	-- client made, an event's own (forget: opened from a row, Card Settings) not.
	function ns.HubTabsOf(hubName, page, forCards)
		local list = {}
		for _, hub in ipairs(HUBS) do
			if hub.name == hubName then
				for _, each in ipairs(hub.pages) do
					if each.tabOf == page and not each.dev
						and not (forCards and (each.forget or not byName[each[1]])) then
						list[#list + 1] = { L[each.label or each[1]], each[1] }
					end
				end
			end
		end
		-- (A card's chips also the page's other icons opened by their own
		-- name (canvas.hubTabs' own): Addons' Loaded card, Find frames, Not
		-- running, Support files, lines of their own in the left list, 2026-12-06.)
		local tile = forCards and byName[page]
		local tabs = tile and tile.canvas and tile.canvas.hubTabs
		for i = 2, tabs and #tabs or 0 do
			local tab = tabs[i]
			if tab.own and not tab.tabOf and byName[tab.name] then
				-- (own: no tab on the page drawn for it, only its line: the
				-- one kind of chip a card still draws, 2026-12-06.)
				list[#list + 1] = { L[tab.label or tab.name], tab.name, own = true }
			end
		end
		return list
	end

	-- The hub's top line's path (menu.MakePageBar): Cinematic, the hub it's
	-- under, the hub (its main page), its band, the page shown (its icon's:
	-- a tab's page is its icon's). Made each time the page shown changes.
	function menu.HubPath(hub)
		-- (Cinematic: a plain link to its page. Its list of the left list's top
		-- lines gone 2026-12-06, the user: "we have the left nav panel".)
		-- (A hub in the Cinematic page (menu.inPage): its tab's overview again.)
		local steps = { { text = L["Cinematic"], open = "", back = menu.inPage[hub.name] and hub.name or nil } }
		for _, each in ipairs(HUBS) do
			if each.name == hub.under then
				steps[#steps + 1] = { text = L[each.label or each.name], open = each.name }
			end
		end
		local tile = hub.current and Lit(hub.current)
		local look = hub.current and hub.current.look
		-- (On the hub's own page, its step is the last: "Cinematic > Visions", no "> General", 2026-12-26.)
		local own = tile and tile == hub.tiles[1]
		steps[#steps + 1] = { text = L[hub.label or hub.name], hub = tile and not own and hub or nil, here = own or nil }
		if tile and not own then
			local text = L[tile.label or tile.english]
			-- (A page opened from a band's own page, Scripts from Auto Cams: that band's step, back to it.)
			if tile.band and tile.folded and ns.BandLabel(tile.band) ~= text then
				steps[#steps + 1] = { text = ns.BandLabel(tile.band), open = hub.name .. "/" .. tile.band }
			end
			steps[#steps + 1] = look and { text = text, open = tile.english } or { text = text, here = true }
			if look then steps[#steps + 1] = { text = L[look], here = true } end
		end
		return steps
	end
	-- (Tools/offline/pagebar.lua, /cine debug favstars: a left-out part's page,
	-- and a line's category by its key.)
	function ns.TestPageLeftOut(page) return menu.PageLeftOut(page) end
	function ns.TestLineCategory(key) return subpages[key] end
	-- (The hub's top line's steps as shown, for the page picked now:
	-- Tools/offline/hubcards.lua, /cine debug favstars.)
	function ns.TestHubPath(hubName)
		for _, hub in ipairs(HUBS) do
			if hub.name == hubName and hub.tiles then
				local texts = {}
				for _, step in ipairs(menu.HubPath(hub)) do texts[#texts + 1] = step.text end
				return texts
			end
		end
	end

	-- A hub's icons in their order, left to right: each one's name (as
	-- ns.OpenOptions takes it), its label as shown and its band (the Demo
	-- Hub's screenshot tour).
	function ns.HubIcons(hubName)
		local list = {}
		for _, hub in ipairs(HUBS) do
			if hub.name == hubName then
				for _, tile in ipairs(hub.tiles or {}) do
					-- (on: its page's switch, on or off (held off: off); nil without
					-- one. A HUD section's is the HUD page's, its icon having no dot.
					-- held: on, but one it's under is off. key: its switch's setting.)
					local switch, on, held = TileSwitch(tile, true) or TileSwitch(tile), nil, nil
					if tile.groupSwitches and #tile.groupSwitches > 0 then
						on = not ns.PageSwitchOff(tile.english)
					elseif switch then
						local isOn, isHeld = SwitchState(switch)
						on, held = isOn and not isHeld, isOn and isHeld or nil
					end
					list[#list + 1] = { name = tile.english, label = L[tile.label or tile.english],
						band = tile.band and ns.BandLabel(tile.band) or "", texture = tile.icon and tile.icon:GetTexture(), on = on,
						held = held, key = switch and switch.key or nil, dev = tile.dev, frame = tile, sub = tile.sub }
				end
			end
		end
		return list
	end

	-- Every hub's name, in order (the Why window's coverage check).
	function ns.HubNames()
		local list = {}
		for _, hub in ipairs(HUBS) do list[#list + 1] = hub.name end
		return list
	end

	-- A page's tabs that are pages of their own (tabOf: the folder tabs beside
	-- its own), in order: each one's name, label and its switch (on: nil
	-- without one), for the Why window's Visions tab.
	function ns.PageTabsOf(name)
		local list = {}
		for _, hub in ipairs(HUBS) do
			for _, page in ipairs(hub.pages) do
				if page.tabOf == name and not page.dev then
					local has = ns.HasPageSwitch(page[1])
					list[#list + 1] = { name = page[1], label = L[page.label or page[1]],
						on = has and not ns.PageSwitchOff(page[1]) or (not has and nil) }
				end
			end
		end
		return list
	end

	-- The hub a page is listed in (made or not: a left-out part's pages aren't),
	-- for ns.OpenOptions' left-out check.
	function menu.HubOfPage(name)
		for _, hub in ipairs(HUBS) do
			for _, page in ipairs(hub.pages) do
				if page[1] == name then return hub.name end
			end
		end
	end
	-- Whether a page or hub is a left-out part's: its hub, or the hub that's
	-- under (Wheels under Quality of life), left out or its line not made.
	-- (Quality of Life's pages aren't even made with it out: by HUBS, not by
	-- their lines. ns.OpenOptions only: a loop over HUBS, no table made.)
	function menu.PageLeftOut(name)
		-- (A look, Style left out: in its feature's hub since 2026-12-11, a loaded one, but
		-- made with Style, so not there; a Vision's or an effect's made with its own part.)
		if ns.STYLE_PAGES and ns.STYLE_PAGES[name] and not ns.ModuleLoaded("style") and not ns.KeptLookPage(name) then
			return true
		end
		local hubName = menu.HubOfPage(name) or name
		for _ = 1, 3 do
			if menu.hidden[hubName] or menu.LeftOut(hubName) then return true end
			local under
			for _, hub in ipairs(HUBS) do
				if hub.name == hubName then under = hub.under break end
			end
			if not under then return false end
			hubName = under
		end
		return false
	end

	function HubTab(name)
		name = ns.CooldownOldPage and ns.CooldownOldPage(name) or name -- (its old tabs' names)
		local tile = byName[name]
		if not tile then return false end
		-- (already on that page, at another of its tabs: left there, unless
		-- that tab is the one asked for by its own name)
		local current = tile.hub.current
		if not (current and current.canvas == tile.canvas and tile.english ~= name) then
			Select(tile)
		end
		return tile.hub.name
	end

	-- The hub icon whose switch is on frame (a part of a shared page with a
	-- switch of its own: tile.switchFrame, or one of its sub-tabs'), picked,
	-- for /cine find on that switch. True when there was one.
	function ns.ShowHubTileOfSwitch(frame)
		-- (Its own icon first, then an icon over a group holding it.)
		for pass = 1, 2 do
			for _, tile in pairs(byName) do
				local mine = pass == 1 and tile.switchFrame == frame
				for _, switch in ipairs(pass == 2 and tile.groupSwitches or {}) do
					if switch.frame == frame then mine = true end
				end
				if mine then
					Select(tile)
					return true
				end
			end
		end
		return false
	end

	-- A hub page shown, from inside the settings (its folder tab: ns.PageTabs).
	function ns.ShowHubPage(name)
		return HubTab(name)
	end

	-- A hub page's switch by its English name, flipped (its folder tab's
	-- right-click), or its line added to owner's tooltip.
	-- (tile.groupSwitches: an icon whose sub-tabs each have a switch (Unit
	-- Frames' Unit frames, Cast bar, Highlight): its Show tab's right-click
	-- turns them all off, or all on when they're all off already. 2026-11-17.)
	local function GroupOn(tile)
		for _, switch in ipairs(tile.groupSwitches) do
			local on, held = SwitchState(switch)
			if on and not held then return true end
		end
		return false
	end
	function ns.FlipPageSwitch(name)
		local tile = byName[name]
		if tile and tile.groupSwitches then
			-- (Off: the ones that were on kept, db.groupKept[name]; on, just
			-- those back, or all of them with none kept. As ns.CascadeHub.)
			local on = GroupOn(tile)
			local db = ns.GetDB()
			db.groupKept = db.groupKept or {}
			local kept = db.groupKept[name]
			if on then kept = {} end
			for _, switch in ipairs(tile.groupSwitches) do
				local now = SwitchState(switch) and true or false
				if on then
					if now then kept[switch.key] = true FlipSwitch(switch) end
				elseif not now and (not kept or kept[switch.key]) then
					FlipSwitch(switch)
				end
			end
			db.groupKept[name] = on and kept or nil
			return
		end
		local switch = tile and TileSwitch(tile, true)
		if switch then FlipSwitch(switch) end
	end
	-- Whether a page's switch (or every one of its group's) is off.
	function ns.PageSwitchOff(name)
		-- (Asked as pages are made at login, by folder tabs greying theirs:
		-- no settings yet then, so none is off. An error here stopped the
		-- setup, Cinematic's pages missing from the left list.)
		if not ns.GetDB() then return false end
		local tile = byName[name]
		if tile and tile.groupSwitches then return not GroupOn(tile) end
		local switch = tile and TileSwitch(tile, true)
		return switch ~= nil and not switch.follows and not SwitchState(switch)
	end
	-- A page's top line's dots and search box, for a button beside them (CooldownPage.lua's Open CDM).
	function ns.HubMenuButton(name)
		local bar = byName[name] and byName[name].hub.bar
		if bar then return bar.more, bar.box end
	end
	-- The key of a page's switch (its icon's), or nil: none.
	function ns.PageSwitchKey(name)
		local tile = byName[name]
		local switch = tile and TileSwitch(tile, true)
		return switch and not switch.follows and switch.key or nil
	end
	-- The hub icon showing on canvas, or nil: a frame several icons share
	-- (the HUD's sections, Nameplates and Names) shows as its frame's own
	-- page otherwise. (Favorites.lua's star: /cine debug favstars 2026-11-20,
	-- 14 icons' stars were their frame's.)
	function ns.HubTileShowing(canvas)
		for _, hub in ipairs(HUBS) do
			local current = hub.current
			if current and current.canvas == canvas then return current.english end
		end
	end
	-- Every switch key a page goes by: its own, or each of its group's (an
	-- icon over tabs with switches of their own: Unit Frames); empty for none.
	-- (Dev/FavStarsTest.lua; the welcome window's links, ShowMe.lua.)
	function ns.PageSwitchKeys(name)
		local tile = byName[name]
		local list = {}
		if tile and tile.groupSwitches and #tile.groupSwitches > 0 then
			for _, switch in ipairs(tile.groupSwitches) do
				if switch.key and not switch.follows then list[#list + 1] = switch.key end
			end
		else
			list[1] = ns.PageSwitchKey(name)
		end
		return list
	end
	-- The one key a folder tab's switch flips, or nil (none, or a group's: several keys). A tab made
	-- by FolderTabs says it (switchKey); a page tab (ns.PageTabs, switchPage) by its page's switch.
	function ns.TabSwitchKey(tab)
		if tab.switchKey then return tab.switchKey end
		if tab.switchPage then
			local keys = ns.PageSwitchKeys(tab.switchPage)
			if #keys == 1 then return keys[1] end
		end
	end
	-- Whether a shown folder tab carries the switch of key (its picked tab's own switch).
	function ns.TabCarriesSwitch(key)
		for _, row in ipairs(ns.tabRows or {}) do
			if row.parent and row.parent:IsVisible() then
				for _, tab in ipairs(row.tabs or {}) do
					if tab.IsOff and tab:IsShown() and ns.TabSwitchKey(tab) == key then return true end
				end
			end
		end
		return false
	end
	-- Whether a page is one by design with no switch at all (tile.noSwitch: Nameplate Quick, 2026-12-16).
	-- (Dev/Sweep.lua's switch tree skips it. Asked only by that check.)
	function ns.PageHasNoSwitchByDesign(name)
		local tile = byName[name]
		return tile ~= nil and tile.noSwitch == true
	end
	-- Whether a page has a switch a right-click on its icon or tab flips.
	function ns.HasPageSwitch(name)
		local tile = byName[name]
		if not tile then return false end
		return (tile.groupSwitches and #tile.groupSwitches > 0) or TileSwitch(tile, true) ~= nil
	end
	-- (/cine debug sweep: every hub icon a right-click can't turn on and off,
	-- as { hub, label }: the user's rule is that every one can, 2026-11-17.)
	function ns.HubTilesWithoutSwitch()
		local list = {}
		for _, hub in ipairs(HUBS) do
			for _, tile in ipairs(hub.tiles or {}) do
				if not tile.tabOf and not ((tile.groupSwitches and #tile.groupSwitches > 0) or TileSwitch(tile, true)) then
					list[#list + 1] = { hub = L[hub.label or hub.name], label = L[tile.label or tile.english] }
				end
			end
		end
		return list
	end
	function ns.PageSwitchTip(owner, name)
		local tile = byName[name]
		if tile and tile.groupSwitches then
			if not GameTooltip:IsOwned(owner) then return end
			if GroupOn(tile) then
				GameTooltip:AddLine(L["On. Right-click to turn all its tabs off."], 0.25, 1, 0.25, true)
			else
				GameTooltip:AddLine(L["Off. Right-click to turn all its tabs on."], 1, 0.25, 0.25, true)
			end
			GameTooltip:Show()
			return
		end
		local switch = tile and TileSwitch(tile)
		if not (switch and GameTooltip:IsOwned(owner)) then return end
		SwitchLine(switch)
		GameTooltip:Show()
	end

	-- A page's switch as its top line shows it (menu.MakePageBar): on, held (off
	-- with one it's under), why it's held. Nil: no switch a click could flip.
	function menu.PageSwitchState(name)
		local tile = byName[name]
		if not tile then return nil end
		if tile.groupSwitches and #tile.groupSwitches > 0 then
			local held = true
			for _, switch in ipairs(tile.groupSwitches) do
				local _, eachHeld = SwitchState(switch)
				if not eachHeld then held = false end
			end
			return GroupOn(tile), held, held and HeldLine(tile.groupSwitches[1].key) or nil
		end
		local switch = TileSwitch(tile, true)
		if not switch or switch.follows then return nil end
		local on, held = SwitchState(switch)
		return on, held or false, held and HeldLine(switch.key) or nil
	end
	-- The page a hub's top line names (its path's last step): the icon's, on any of its tabs; a frame's one look, its own.
	function menu.NamedPage(hub)
		local tile = hub.current and (hub.current.look and hub.current or Lit(hub.current))
		if tile and tile.lookTabs then return nil end
		return tile and tile.english
	end

	-- A page's name as its icon shows it, by its English name.
	function ns.PageLabel(name)
		for _, hub in ipairs(HUBS) do
			for _, page in ipairs(hub.pages) do
				if page[1] == name then return L[page.label or name] end
			end
		end
		return L[name]
	end

	-- The hub a page is in, by its English name ("UI Manager", "Style"...),
	-- or nil when it's not known. ns.PageTabs keeps only a page's own hub's
	-- tabs (2026-11-17: the frames' looks moved to the Style hub, their
	-- shared tab lists split by hub). ns.PAGE_HUB: pages that are only another
	-- page's icons (canvas.hubTabs), not in HUBS.
	-- (A table on ns, not a local: this block's locals are near Lua's cap.)
	-- (The links' tabs: the Links page's, FrameLinks.lua, 2026-11-17; in the
	-- Interface hub's Addons band since 2026-12-09.)
	ns.PAGE_HUB = {
		["Unit Frame Links"] = "UI Manager", ["Chat Links"] = "UI Manager", ["Buffs Links"] = "UI Manager",
		["Minimap Links"] = "UI Manager", ["Quest Tracker Links"] = "UI Manager", ["Cooldown Links"] = "UI Manager",
		["Swing Links"] = "UI Manager",
		["Cooldown Settings"] = "UI Manager" }
	function ns.PageHub(name)
		if type(name) ~= "string" then return nil end
		if ns.PAGE_HUB[name] then return ns.PAGE_HUB[name] end
		if name:find("^HUD:") then return "UI Manager" end
		for _, hub in ipairs(HUBS) do
			for _, page in ipairs(hub.pages) do
				if page[1] == name then return hub.name end
			end
		end
		local tile = byName[name]
		return tile and tile.hub and tile.hub.name or nil
	end
	-- Whether a page is there to open on this client: a page of its own, or a
	-- hub tab of one (Nameplate Marks). ns.StyleIcon's and
	-- ns.SettingsIcon's links hide without it.
	function ns.PageMade(name)
		if ns.settingsCanvases and ns.settingsCanvases[name] then return true end
		local tile = byName[name]
		return tile ~= nil and tile.canvas ~= nil
	end
	-- Whether that page is the one on screen now (a hub tab: its tab picked).
	-- /cine debug stylelinks: where a link's click landed.
	function ns.PageOnScreen(name)
		local tile = byName[name]
		if tile and tile.canvas then
			return tile.canvas:IsVisible() and tile.hub.current == tile
		end
		local canvas = ns.settingsCanvases and ns.settingsCanvases[name]
		return canvas ~= nil and canvas:IsVisible()
	end
	-- The canvas a page is drawn on: its own, or the one whose tab it is (Smart:
	-- Nameplate Style's). For the checks (Tools/offline/styletabs.lua, stylebacklinks.lua).
	function ns.PageCanvas(name)
		local tile = byName[name]
		return tile and tile.canvas or ns.SettingsPageCanvas(name)
	end
	-- A page's name as its icon shows it, its hidden icons' too (Names).
	function ns.PageTileLabel(name)
		local tile = byName[name]
		if tile and tile.label then return L[tile.label] end
		return ns.PageLabel(name)
	end

	-- Whether a page (its English name; nil: the main page) goes by every
	-- one of parts (lower case): each found in its name, its label, the page
	-- it's a tab of, its hub's or the hub that's under, in English or the
	-- language shown. (/cine find Style|Names|fade time.)
	function ns.PageOnPath(name, parts)
		local known = {}
		local function add(text)
			if type(text) == "string" then
				known[#known + 1] = text:lower()
				known[#known + 1] = L[text]:lower()
			end
		end
		local function addHub(hub)
			add(hub.name)
			add(hub.label)
		end
		add(name or "Cinematic")
		for _, hub in ipairs(HUBS) do
			for _, page in ipairs(hub.pages) do
				if page[1] == name then
					add(page.label)
					add(page.tabOf)
					addHub(hub)
					for _, each in ipairs(HUBS) do
						if each.name == hub.under then addHub(each) end
					end
				end
			end
		end
		for _, part in ipairs(parts) do
			local found = false
			for _, text in ipairs(known) do
				if text:find(part, 1, true) then found = true break end
			end
			if not found then return false end
		end
		return true
	end

	-- A page's place in the menu, for /cine find's results (UI/Find.lua):
	-- crumbs, the names shown top down (Visions, Heal Vision; a tab's page
	-- before it), words, all of them in English and as shown, lower case,
	-- dev, a dev copy's page (dev = true in HUBS), and icon, its menu icon.
	local pathCache = {}
	function ns.PagePath(name)
		local key = name or "Cinematic"
		if pathCache[key] then return pathCache[key] end
		local path = { crumbs = {}, words = {}, dev = false }
		local function addWords(text)
			if type(text) ~= "string" then return end
			path.words[#path.words + 1] = text:lower()
			path.words[#path.words + 1] = L[text]:lower()
		end
		local function crumb(text, shown)
			if type(text) ~= "string" then return end
			addWords(text)
			local label = shown or L[text]
			if path.crumbs[#path.crumbs] ~= label then path.crumbs[#path.crumbs + 1] = label end
		end
		for _, hub in ipairs(HUBS) do
			for _, page in ipairs(hub.pages) do
				if page[1] == name and #path.crumbs == 0 then
					for _, each in ipairs(HUBS) do
						if each.name == hub.under then crumb(each.label or each.name) end
					end
					crumb(hub.label or hub.name)
					if page.tabOf then crumb(page.tabOf, ns.PageLabel(page.tabOf)) end
					addWords(page.label)
					path.dev = page.dev and true or false
					path.icon = page[2] -- (its menu icon: the results window's rows)
				end
			end
		end
		crumb(key, ns.PageLabel(key))
		pathCache[key] = path
		return path
	end

	-- Whether words (lower case) name a page (its English name; nil: the main
	-- page) in menu order, top down: the left list's page, the icon group, the
	-- page it's a tab of, the page itself (in English or the language shown).
	-- A name of many words takes them all (/cine find ui visibility minimap).
	function ns.PageOnPathInOrder(name, words)
		local levels = {}
		local function level(...)
			local known = {}
			for i = 1, select("#", ...) do
				local text = select(i, ...)
				if type(text) == "string" then
					known[#known + 1] = text:lower()
					known[#known + 1] = L[text]:lower()
				end
			end
			if #known > 0 then levels[#levels + 1] = known end
		end
		local found
		for _, hub in ipairs(HUBS) do
			for _, page in ipairs(hub.pages) do
				if not found and page[1] == name then
					found = true
					for _, each in ipairs(HUBS) do
						if each.name == hub.under then level(each.name, each.label) end
					end
					level(hub.name, hub.label)
					level(page.section)
					level(page.tabOf)
				end
			end
		end
		local page
		for _, hub in ipairs(HUBS) do
			for _, each in ipairs(hub.pages) do
				if each[1] == name then page = each end
			end
		end
		level(name or "Cinematic", page and page.label)
		local at = 1
		for _, word in ipairs(words) do
			local hit
			for i = at, #levels do
				for _, text in ipairs(levels[i]) do
					if text:find(word, 1, true) then hit = i break end
				end
				if hit then break end
			end
			if not hit then return false end
			at = hit
		end
		return true
	end

	-- A hub page's icon by its English name (nil for a page with none).
	function ns.PageIcon(name)
		for _, hub in ipairs(HUBS) do
			for _, page in ipairs(hub.pages) do
				if page[1] == name then
					return type(page[2]) == "function" and page[2]() or page[2]
				end
			end
		end
	end

	-- A hub's pages as the CineMode page's tabs list them (a page's tabs
	-- left out, and pages this client hasn't): each one's name, label, icon and
	-- intro, and its switch (on; held: off with the hub's; fixed: can't be
	-- flipped from there). Second, the hub's name as shown.
	function ns.HubPageStates(hubName)
		for _, hub in ipairs(HUBS) do
			if hub.name == hubName then
				local list = {}
				for _, page in ipairs(hub.pages) do
					local tile = not page.tabOf and byName[page[1]]
					if tile then
						local switch = TileSwitch(tile, true)
						local on, held = false, false
						if switch then on, held = SwitchState(switch) end
						local content = tile.resetContent or (tile.canvas and tile.canvas.content)
						list[#list + 1] = { name = page[1], label = L[page.label or page[1]],
							icon = type(page[2]) == "function" and page[2]() or page[2],
							intro = content and content.introText, hasSwitch = switch ~= nil, dev = page.dev,
							section = page.section, sub = page.sub,
							on = on, held = held, fixed = (switch and switch.follows or held) and true or false,
							key = switch and switch.key or nil }
					end
				end
				return list, L[hub.label or hub.name]
			end
		end
	end

	-- A hub's icons, left to right, each with its tabs (2026-11-16: the
	-- CineMode Overview, every page and tab with a switch): as HubPageStates
	-- gives a page, plus band, and tabs: { name, label, hasSwitch, on, held,
	-- fixed, shared } each. shared: the icon's own switch (or the HUD's for
	-- its sections), turned on and off there. An icon's tabs: its Show in
	-- list's (ns.ShowInTabs, Show in itself being the icon), else its pages
	-- with tabOf it.
	local function StateOf(switch)
		if not switch then return { hasSwitch = false, on = false, held = false, fixed = false } end
		local on, held = SwitchState(switch)
		-- (key, follows: whose switch it goes by, for the CineMode page's "with HUD".)
		return { hasSwitch = true, on = on, held = held, fixed = (switch.follows or held) and true or false,
			key = switch.key, follows = switch.follows and true or false }
	end
	function ns.HubOverview(hubName)
		for _, hub in ipairs(HUBS) do
			if hub.name == hubName then
				local list = {}
				for _, tile in ipairs(hub.tiles or {}) do
					local own = TileSwitch(tile, true)
					local switch = own or TileSwitch(tile)
					local entry
					if tile.groupSwitches and #tile.groupSwitches > 0 then
						-- (Its tabs' switches together, Unit Frames' Unit frames, Cast
						-- bar and Highlight: its card's Off and On flip them all,
						-- ns.FlipPageSwitch; on while any is. The HUD's till 2026-12-07,
						-- no Off: the user's "cant off disable all these rules?")
						local held = true
						for _, each in ipairs(tile.groupSwitches) do
							local _, eachHeld = SwitchState(each)
							if not eachHeld then held = false end
						end
						entry = { hasSwitch = true, on = GroupOn(tile), held = held, fixed = held, group = true }
						switch = nil
					else
						entry = StateOf(switch)
						-- (No switch of its own, a HUD section: shows the HUD's, flipped there.)
						if switch and not own then entry.fixed, entry.shared = true, true end
					end
					local content = tile.resetContent or (tile.canvas and tile.canvas.content)
					entry.name, entry.label = tile.english, L[tile.label or tile.english]
					entry.icon = tile.icon and tile.icon:GetTexture()
					entry.intro, entry.dev, entry.band = content and content.introText, tile.dev, tile.band
					entry.tabs = {}
					local key = tile.showIn
					local tabs = key and ns.ShowInTabs and ns.ShowInTabs(key) or ns.HubTabsOf(hubName, tile.english)
					for _, tab in ipairs(tabs) do
						local page = tab[2]
						-- (only this hub's: an Interface icon's list has its Style pages too)
						if page ~= tile.english and byName[page] and byName[page].hub == hub then
							local tabSwitch = TileSwitch(byName[page])
							local state = StateOf(tabSwitch)
							state.name, state.label = page, tab[1]
							if tabSwitch and switch and tabSwitch.key == switch.key then state.shared = true end
							entry.tabs[#entry.tabs + 1] = state
						end
					end
					list[#list + 1] = entry
				end
				return list, L[hub.label or hub.name]
			end
		end
	end
	-- A hub's General switch (2026-11-16: Interface's, Visions'): off, every
	-- other page switch of the hub goes off too, the ones that were on kept
	-- (db.hubKept); on, those come back on. Each through its own box, so its
	-- page puts itself right. (Lazy pages made first: their switches with them.)
	function ns.CascadeHub(hubName, generalKey, on)
		local db = ns.GetDB()
		if not db then return end
		db.hubKept = db.hubKept or {}
		-- (Its pages made on first open made first, just this hub's: their switches with them.)
		if ns.MakeLazyPages then
			local pages = {}
			for _, hub in ipairs(HUBS) do
				if hub.name == hubName then
					for _, page in ipairs(hub.pages) do
						local canvas = ns.settingsCanvases and ns.settingsCanvases[page[1]]
						if canvas then pages[#pages + 1] = { canvas = canvas } end
					end
				end
			end
			ns.MakeLazyPages("a hub's General switch", pages)
		end
		for _, hub in ipairs(HUBS) do
			if hub.name == hubName then
				local kept = on and db.hubKept[hubName] or {}
				local done = { [generalKey] = true }
				for _, page in ipairs(hub.pages) do
					local tile = byName[page[1]]
					local switch = tile and TileSwitch(tile)
					if switch and switch.check and not switch.follows and not done[switch.key] then
						done[switch.key] = true
						local now = KeyGet(switch.key) and true or false
						local want = on and kept[switch.key] or false
						if not on and now then kept[switch.key] = true end
						if want ~= now then
							switch.check:SetChecked(want)
							switch.check:GetScript("OnClick")(switch.check, "LeftButton")
						end
					end
				end
				db.hubKept[hubName] = not on and kept or nil
			end
		end
		if ns.PaintPageSwitches then ns.PaintPageSwitches() end
	end

	-- A tab's page switch flipped, as a right-click on its tab does.
	function ns.FlipTabSwitch(name)
		local switch = byName[name] and TileSwitch(byName[name])
		if switch then FlipSwitch(switch) end
	end
end

-- (name in English, as ns.OpenOptions takes it; shown in the game's language,
-- or as shown if given.)
local function RegisterSubpage(subpanel, name, shown)
	subpanel.name = shown or L[name]
	subpanel.pageName = name -- (ns.PageSettings)
	subpanel.parent = "Cinematic"
	-- (Its controls refreshed as it comes into view if a Refresh passed it by
	-- while hidden. A child of its own, so the page's OnShow stays the page's.)
	local watch = CreateFrame("Frame", nil, subpanel)
	watch:SetScript("OnShow", function()
		ns.lastOptionsPage = name -- (Cinematic_ToggleSettings)
		if ns.FavoriteStarsPaint then ns.FavoriteStarsPaint() end -- (Favorites.lua)
		if subpanel.stale then
			subpanel.stale = nil
			Refresh()
		end
	end)
	subpanel.pageWatch = watch
	subpages[name] = subpanel
	-- (Kept by name for good, hub pages too: ns.SettingsPageCanvas.)
	ns.settingsCanvases = ns.settingsCanvases or {}
	ns.settingsCanvases[name] = subpanel
	local page = { name = shown or L[name], key = name, canvas = subpanel }
	searchPages[#searchPages + 1] = page
	ns.WatchSettingsCanvas(subpanel)
	-- (a hub's page: shown in its place there, not listed on its own; the hub
	-- has the search box and Reset page)
	if HubAdd(subpanel, name, page) then
		-- (unless the hub has the page's name, and is listed under it)
		if subpages[name] == subpanel then subpages[name] = nil end
		return
	end
	-- Its own search box, for just its settings, left of Reset page.
	if subpanel.content and subpanel.resetButton then
		local box = CreateSearch(subpanel, subpanel.content, { page })
		box:SetPoint("RIGHT", subpanel.resetButton, "LEFT", -12, 0)
		subpanel.searchBox = box -- (the CineMode page narrows it: its tabs run under it)
		if ns.AddFavoriteStar then ns.AddFavoriteStar(box) end -- (Favorites.lua: left of it)
		-- (Its top right since 2026-12-05: the page menu (menu.MakePageBar), the
		-- search and Reset page in it; the button itself never shown.)
		if not menu.hubIconRow then
			local reset, content = subpanel.resetButton, subpanel.content
			reset:HookScript("OnShow", reset.Hide)
			reset:Hide()
			local bar = menu.MakePageBar(content, box, { anchor = { "TOPRIGHT", content, "TOPRIGHT", -8, -8 },
				reset = function() return not subpanel.noReset and pageKeys[content] ~= nil and content or nil end,
				left = 16, top = -19, content = function() return content end,
				path = function()
					return { { text = L["Cinematic"], open = "" }, { text = subpanel.name, here = true } }
				end })
			subpanel.pageBar = bar
			content:HookScript("OnShow", bar.Paint) -- (its title line taken in as it's first shown)
		end
	end
	menu.Add(name, subpanel, L[name])
end

-- The landing page (Cinematic, 2026-11-17; the CineMode page before):
-- every part's pages with when they work, and CineMode's own settings.
function PageMakers.CreateRevealPanel()
	local canvas, content = CreateScrollPage()
	mainCanvas = canvas
	canvas.name = "Cinematic"
	-- (Its own settings keep the CineMode page's name, the General tab's the
	-- main page's: ns.PageSettings, the profile modules' addresses.)
	canvas.pageName = "CineMode"
	local PickTab -- (the body's: ns.OpenCineModeOverview picks the first tab)

	-- (Everything below is made the first time the page is needed, not at
	-- login: lazyPages, 2026-12-03, Tools/lazy-pages-plan.md. Not indented a
	-- step more, to keep the change small.)
	local function MakeBody()
	-- The header, the old main page's: Cinematic, its "?" and version, and
	-- at the right the CineMode block, the search and Reset addon.
	local HEADER_H = 34
	local brand = Label(content, "GameFontNormalLarge", "Cinematic")
	brand:SetPoint("TOPLEFT", 16, -16)
	-- (The version: "dev" for the development copy, or run from the source,
	-- where the packager hasn't filled it in.)
	local version = ns.Version()
	if version:find("project%-version") then version = "dev" end
	local versionLabel = Label(content, "GameFontDisableSmall", version)
	PageIntro(content, brand, L["Cinematic is about bringing Azeroth to life: your screen changes with the moment you're in, hiding what you don't need and showing what you do."])
	versionLabel:SetPoint("LEFT", content.pageHelp, "RIGHT", 6, 0)
	local resetAddon = ns.PanelButton(content)
	resetAddon:SetSize(140, 22)
	resetAddon:SetPoint("TOPRIGHT", content, "TOPRIGHT", -16, -12)
	resetAddon:SetText(L["Reset addon"])
	resetAddon.searchSkip = true
	Tooltip(resetAddon, L["Reset Settings keeps what you made, Reset EVERYTHING deletes it all, and both reload the UI."])
	resetAddon:SetScript("OnClick", function() ns.ShowResetPopup() end)
	-- (No profile name here since 2026-12-06, the user: "remove the preview of
	-- what profile you are on". The Profiles page says it.)
	-- (No Theme button here since 2026-12-06, the user: "hide the theme link
	-- on the main setting page". Style > Themes is reached from Style.)

	-- Folder tabs at the top (2026-11-17): a tab for each hub CineMode works
	-- through, a row for each of its pages and their tabs (a click on one
	-- opens it), each with when it works: Off or On, or, for one with an Allow
	-- outside CineMode tick, Off, CineMode (only while it's on) or Always
	-- (while it's off too). Then Settings, this page's own (everything made on
	-- it below the rows, moved onto host). In the left list's order (menu.order,
	-- the user 2026-12-07: "make the order of the top follow the new left nav").
	-- (The Overview first, 2026-12-17, the user: the four hub tabs replaced by this one
	-- (UI/OverviewPage.lua: the four hubs' pages in one view). The hubs' tabs stay made,
	-- hidden below, the checks pick them; their lines in the left list are the way in.)
	local SECTIONS = {
		{ "Overview", L["Overview"], L["CineMode, and the parts of Cinematic one by one."] },
		{ "UI Manager", L["Interface"], L["What fades in CineMode, and what brings it back."] },
		{ "Camera", L["Camera"], L["The camera coming alive."] },
		{ "Atmosphere", L["Atmosphere"], L["How the world looks and sounds in CineMode."] },
		{ "Visions", L["Visions"], L["Effects that play over the world when something happens."] },
		{ "Style", L["Style"], L["How the whole interface looks."] },
	}
	-- (A left-out part's tab isn't made: its pages aren't there. Settings >
	-- Unloaded lists it instead. 2026-12-05.)
	canvas.leftOut = {} -- (each left-out part's section, for the Unloaded tab; on canvas: Lua's local caps)
	for i = #SECTIONS, 1, -1 do
		if ns.HubLeftOut(SECTIONS[i][1]) then
			table.insert(canvas.leftOut, 1, table.remove(SECTIONS, i))
		end
	end
	local SETTINGS_TAB = #SECTIONS + 1
	local overview, host, FillOverview
	local picked = 1 -- (the tab shown, kept while the game runs)
	local tabList = {}
	-- (Each hub's tab a container, 2026-11-17: a right-click turns off every
	-- page of the hub with a switch, or on again when all are off, as the
	-- HUD's group tabs do; greyed while all are off.)
	local function HubSwitched(hubName)
		local any, on = false, false
		for _, entry in ipairs(ns.HubOverview(hubName) or {}) do
			if entry.name and ns.HasPageSwitch(entry.name) then
				any = true
				on = on or not ns.PageSwitchOff(entry.name)
			end
		end
		return any, on
	end
	for i, section in ipairs(SECTIONS) do
		-- (The Overview: no switch of its own, it is the four hubs in one view.)
		tabList[i] = { section[2], section[3], off = section[1] ~= "Overview" and function()
			local any, on = HubSwitched(section[1])
			return any and not on
		end or nil }
	end
	tabList[SETTINGS_TAB] = { L["Settings"], L["How fast the UI fades, the Calm Timer, and what takes you out of CineMode."] }
	-- (Favorites, after Settings: there while you have one, canvas.favSync.
	-- Its line in the left list till 2026-12-05, the user's "1 + 2".)
	tabList[SETTINGS_TAB + 1] = { L["Favorites"], L["Your favorite places, a tile each. Click one to open it there."] }
	local function FlipHub(i)
		local section = SECTIONS[i]
		if not section then return end
		local any, on = HubSwitched(section[1])
		if not any then return end
		for _, entry in ipairs(ns.HubOverview(section[1]) or {}) do
			if entry.name and ns.HasPageSwitch(entry.name) and (not ns.PageSwitchOff(entry.name)) == on then
				ns.FlipPageSwitch(entry.name)
			end
		end
		Refresh()
		if picked < SETTINGS_TAB and FillOverview then FillOverview() end
	end
	local tabsPanel, tabButtons, ShowTabs, tabsBase = ns.FolderTabs(content, tabList, function(i) PickTab(i) end,
		nil, nil, FlipHub)
	-- (Settings no longer set apart from the hubs' tabs, 18 px out: the user
	-- 2026-12-06, "remove the gap". Every tab TAB_GAP apart, as FolderTabs
	-- places them.)
	local ShowTab = ShowTabs
	-- (The hubs' tabs and Style's hidden: the Overview is their one tab.)
	-- (Nor the Overview's, Settings' and Favorites' since 2026-12-26: the Overview's lines open them, "< Cinematic" over
	-- them comes back. The row's room goes with it: HEADER_H's line is the page's top.)
	for i = 1, #tabButtons do tabButtons[i]:Hide() end
	tabsPanel:SetAlpha(0)
	tabButtons[1].canFlip = true -- (a right-click does nothing: no switch of its own, the four hubs in one view; true keeps ns.TabContainer from giving it one)
	ShowTabs(1)
	-- CineMode on or off, a status block under the header (2026-11-17): green
	-- while it's fading things, red while it isn't; its icon, "CineMode is
	-- on/off" large, one short line under it (off: what's keeping it off),
	-- and a big switch at the right that turns it on or off (the Toggle
	-- CineMode key). The rest in its tooltip: what you're doing now, as the
	-- Why window's top. A click on it while off opens the setting keeping it
	-- off. Kept up to date while it shows. (Its height fixed, the tabs
	-- placed on the page, not on it: one sized by its text never settled.)
	-- In the top row since 2026-12-06 (the user: "can we get cinemode is on in
	-- the top row?"): one line, left of the search icon (placeHeader, where
	-- the profile's name was); its short line hidden, its tooltip says it.
	local BANNER_H = 26
	local BIG_W, BIG_H = 40, 20
	local banner = CreateFrame("Button", nil, content)
	-- (Just room for its words and switch.)
	banner:SetSize(200, BANNER_H)
	banner.searchSkip = true
	banner.edge = banner:CreateTexture(nil, "BACKGROUND", nil, -8)
	banner.edge:SetAllPoints()
	banner.back = banner:CreateTexture(nil, "BACKGROUND", nil, -7)
	banner.back:SetPoint("TOPLEFT", 1, -1)
	banner.back:SetPoint("BOTTOMRIGHT", -1, 1)
	local bannerGlow = banner:CreateTexture(nil, "HIGHLIGHT")
	bannerGlow:SetAllPoints(banner.back)
	bannerGlow:SetColorTexture(1, 1, 1, 0.03)
	banner.icon = banner:CreateTexture(nil, "ARTWORK")
	banner.icon:SetSize(18, 18)
	banner.icon:SetPoint("LEFT", 0, 0)
	banner.icon:Hide() -- (flat: just the words and the switch, the user 2026-12-17)
	banner.icon:SetTexture("Interface\\Icons\\INV_Misc_Spyglass_02")
	banner.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	banner.title = banner:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	banner.title:SetPoint("LEFT", banner, "LEFT", 0, 0)
	-- (The big switch: green with its knob at the right while CineMode is
	-- set on, dark with it at the left while it's off.)
	local big = CreateFrame("Button", nil, banner)
	ns.MakeSwitchLook(big, BIG_W, BIG_H) -- (the menus' green pill, as the rows')
	big:SetPoint("RIGHT", banner, "RIGHT", 0, 0)
	local function BannerTip(self)
		local on = ns.lastCinematic
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
		-- (Its words from the state, not read back off banner.title: that's
		-- empty till the first PaintBanner, error tooltip-settext-empty-fontstring.)
		GameTooltip:SetText(on and L["CineMode is on"] or L["CineMode is off"], 1, 0.82, 0)
		if on then
			GameTooltip:AddLine(L["Your interface fades away but comes back when you need it to."], 1, 1, 1, true)
		else
			GameTooltip:AddLine(L["Nothing fades right now."], 1, 1, 1, true)
			if banner.reason and banner.reason ~= "" then GameTooltip:AddLine(banner.reason, 1, 0.5, 0.5, true) end
		end
		if ns.WhyNowWords then
			GameTooltip:AddLine(L["Now: %s"]:format(ns.WhyNowWords()), 0.6, 0.6, 0.6, true)
		end
		if self == big then
			GameTooltip:AddLine(ns.IsCineModeOn() and L["Click to turn CineMode off."] or L["Click to turn CineMode on."],
				0.6, 0.6, 0.6, true)
		elseif not on and banner.page then
			GameTooltip:AddLine(L["Click to see why."], 0.6, 0.6, 0.6, true)
		end
		GameTooltip:Show()
	end
	local function PaintBanner()
		if not ns.GetDB() then return end
		if ns.lastCinematic then
			banner.edge:SetColorTexture(0, 0, 0, 0)
			banner.back:SetColorTexture(0, 0, 0, 0)
			banner.title:SetText(L["CineMode"])
			banner.title:SetTextColor(1, 0.82, 0)
			banner.reason, banner.page = nil, nil
		else
			local text, page = "", nil
			if ns.CineOffReason then text, page = ns.CineOffReason() end
			banner.edge:SetColorTexture(0, 0, 0, 0)
			banner.back:SetColorTexture(0, 0, 0, 0)
			banner.title:SetText(L["CineMode"])
			banner.title:SetTextColor(1, 0.82, 0)
			banner.reason, banner.page = text, page or "CineMode"
		end
		-- (As wide as its words and switch need: icon, words, switch.)
		local words = banner.title:GetStringWidth()
		banner:SetWidth(math.ceil(tonumber(words) or 0) + 12 + BIG_W)
		ns.PaintSwitchLook(big, ns.IsCineModeOn() and true or false)
		for _, owner in ipairs({ banner, big }) do
			if GameTooltip:IsOwned(owner) then BannerTip(owner) end
		end
	end
	big:SetScript("OnClick", function()
		if Cinematic_ToggleCineMode then Cinematic_ToggleCineMode() end
		PaintBanner()
	end)
	big:SetScript("OnEnter", BannerTip)
	big:SetScript("OnLeave", function() GameTooltip:Hide() end)
	banner:SetScript("OnClick", function(self)
		if not self.page then return end
		-- (Off by one of this page's own settings: its Settings tab.)
		if self.page ~= "CineMode" then ns.OpenOptions(self.page) else PickTab(SETTINGS_TAB) end
	end)
	banner:SetScript("OnEnter", BannerTip)
	banner:SetScript("OnLeave", function() GameTooltip:Hide() end)
	banner:SetScript("OnShow", PaintBanner)
	-- (Painted now too: a page made on its first show is built already shown,
	-- so this OnShow doesn't run till the next show; till the first tick the
	-- banner had no words.)
	PaintBanner()
	-- (Twice a second while it shows: CineMode comes and goes with fights.)
	local bannerWait = 0
	ns.SetOnUpdate(banner, function(_, elapsed)
		bannerWait = bannerWait + elapsed
		if bannerWait < 0.5 then return end
		bannerWait = 0
		PaintBanner()
	end)
	-- (The tabs right under the top row: no block between them since 2026-12-06.)
	tabsBase:SetPoint("TOPLEFT", content, "TOPLEFT", 8, -(16 + HEADER_H))
	tabsPanel:SetPoint("TOPLEFT", tabsBase)
	tabsPanel:SetPoint("RIGHT", content, "RIGHT", -8, 0)
	tabsPanel:SetHeight(1) -- (just its top edge, a line under the tabs)

	-- (Search over all of Cinematic's settings. Since 2026-12-06 (the user's
	-- "same search as the newly made one") at the top right, left of the page
	-- menu's dots; no longer a box on the tab row, under the CineMode banner.
	-- Since 2026-12-10 Reset page (every tab) and Reset addon both in it.
	-- Fields on canvas,
	-- not locals: MakeBody is near Lua's 200.)
	local searchBox = CreateSearch(canvas, content)
	ns.mainSearchBox = searchBox -- (Tools/offline/lazysearch.lua)
	searchBox:SetWidth(200)
	-- (The dots since 2026-12-26, "Reset..." from 2026-12-10, the user's "dots only": where every other page has
	-- them, right of this page's scroll frame. So they're on a frame over the scroll bar's strip too, moving with the
	-- page and cut at its edges, and the bar starts under them.)
	local strip = CreateFrame("Frame", nil, canvas)
	strip:SetPoint("TOPLEFT", canvas.scroll)
	strip:SetPoint("BOTTOMRIGHT", canvas.scroll, "BOTTOMRIGHT", SCROLLBAR_WIDTH, 0)
	strip:SetFrameLevel(canvas.scroll:GetFrameLevel() + 5)
	strip:SetClipsChildren(true)
	local scrollBar = canvas.scroll.ScrollBar
	if scrollBar then
		scrollBar:ClearAllPoints()
		scrollBar:SetPoint("TOPLEFT", canvas.scroll, "TOPRIGHT", 6, -(16 + HEADER_H))
		scrollBar:SetPoint("BOTTOMLEFT", canvas.scroll, "BOTTOMRIGHT", 6, 16)
	end
	canvas.pageBar = menu.MakePageBar(content, searchBox, { moreParent = strip,
		anchor = { "TOPRIGHT", content, "TOPRIGHT", SCROLLBAR_WIDTH - 8, -12 },
		reset = function()
			return not canvas.noReset and pageKeys[content] ~= nil and content or nil
		end, left = 16, top = -19, open = true,
		moreTip = L["Reset this page's settings, or all of Cinematic."],
		more = function()
			-- (ADDON in capitals, the user 2026-12-10.)
			local list = { { L["Reset ADDON"], function() ns.ShowResetPopup() end, red = true } }
			-- (Our Edit Mode layout made again from the code, undoing changes to it, while there's one: the Customize
			-- panel's Regenerate till 2026-12-26. Edit Mode then back on the profile's layout if this isn't it.)
			local layout = ns.LAYOUT_NAME
			if ns.LayoutMakeable and ns.LayoutMakeable(layout) and ns.LayoutState(layout) then
				table.insert(list, 1, { L["Regenerate layout"], function()
					if not ns.RegenerateLayout(layout) then return end
					if (ns.db.editModeLayout or "") ~= layout then
						ns.chardb.layoutPending = nil
						ns.ApplyProfileLayout()
					end
				end })
			end
			return list
		end })
	-- (The CineMode block left of the search box, always open here. The Reset
	-- addon button made, never shown: its click is the menu's.)
	canvas.resetAddon, canvas.cineBlock, canvas.versionLabel = resetAddon, banner, versionLabel -- (the tests')
	resetAddon:Hide()
	-- (The box narrower while the block would still reach the version, to 120
	-- at least. Cost: once, as the page is made.)
	function canvas.placeHeader()
		banner:ClearAllPoints()
		banner:SetPoint("RIGHT", searchBox.Left or searchBox, "LEFT", -14, 0)
		searchBox:SetWidth(200)
		local left, after = banner:GetLeft(), versionLabel:GetRight()
		if left and after and left < after + 12 then
			searchBox:SetWidth(math.max(120, 200 - (after + 12 - left)))
		end
	end
	canvas.placeHeader()
	-- (The Reset page button never shown: its click is the menu's.)
	if canvas.resetButton then
		canvas.resetButton:HookScript("OnShow", canvas.resetButton.Hide)
		canvas.resetButton:Hide()
	end

	-- (No title on the Settings tab, 2026-11-17: its own tabs start the page.
	-- This empty frame is where they and Reset page hang.)
	local title = CreateFrame("Frame", nil, content)
	title:SetSize(1, 1)
	title:SetPoint("TOPLEFT", tabsPanel, "BOTTOMLEFT", 8, -14)

	overview = CreateFrame("Frame", nil, content)
	overview:SetPoint("TOPLEFT", tabsPanel, "BOTTOMLEFT", 8, -12)
	overview:SetPoint("RIGHT", content, "RIGHT", -16, 0)
	overview:SetHeight(1)
	overview.searchSkip = true -- (the settings' own pages are what search finds)
	-- (No line on what the tab's hub is for over its list since 2026-12-06,
	-- the user: "remove this". Its tab's tooltip says it.)
	-- (Look since 2026-12-06: the hub's pages as cards, one a row under each
	-- band's heading, as on its General page (ns.HubCards, the user's "i want a
	-- unified style"); a page's on and off, and Off, CineMode and Always for one
	-- with Allow outside CineMode ticks, as buttons at its card's top right in
	-- its dot's place. Rows, pill switches and chips with switches before.)
	local SEG_H = 18

	-- (A page's Allow outside CineMode ticks, which choice is picked and its writes: UI/OverviewPage.lua.)
	local TicksOf, Picked = ns.OutsideTicksOf, ns.OutsidePicked
	local CHOICES_CINE = { L["Off"], L["CineMode"], L["Always"] }
	local CHOICES_PLAIN = { L["Off"], L["On"] } -- (a page with no ticks)
	-- (A choice the row can't take now, and why.)
	local function Inert(row, i) return ns.OutsideInertLine(row.entry, row.ticks, i) end
	local function Choose(row, i)
		if row.entry and ns.OutsideApply(row.entry, row.ticks, i) then FillOverview() end
	end
	local function ChoiceTip(self)
		local row, i = self.row, self.index
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(self.label:GetText() or "", 1, 0.82, 0)
		local tip
		if i == 1 then
			tip = L["This page does nothing."]
		elseif i == 2 and not row.ticks then
			tip = L["This page works as its settings say."]
		elseif i == 2 and row.ticks.cineOnly then
			tip = L["Works while CineMode is on, and outside it while friendly nameplates show."]
		elseif i == 2 then
			tip = L["Works only while CineMode is on."]
		else
			tip = L["Works while CineMode is off too."]
		end
		GameTooltip:AddLine(tip, 1, 1, 1, true)
		local why = Inert(row, i)
		if why then GameTooltip:AddLine(why, 1, 0.25, 0.25, true) end
		GameTooltip:Show()
	end
	-- (Its choices side by side, the last at the row's right: Off, CineMode
	-- and Always, for a page with Allow outside CineMode ticks.)
	local function MakeChoices(row)
		local list = {}
		for i = 1, 3 do
			local choice = CreateFrame("Button", nil, row)
			choice:SetHeight(SEG_H)
			choice.edge = choice:CreateTexture(nil, "BACKGROUND")
			choice.edge:SetAllPoints()
			choice.edge:SetColorTexture(0.35, 0.35, 0.37, 1)
			choice.bg = choice:CreateTexture(nil, "BORDER")
			choice.bg:SetPoint("TOPLEFT", 1, -1)
			choice.bg:SetPoint("BOTTOMRIGHT", -1, 1)
			local hover = choice:CreateTexture(nil, "HIGHLIGHT")
			hover:SetAllPoints(choice.bg)
			hover:SetColorTexture(1, 1, 1, 0.08)
			choice.label = choice:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
			choice.label:SetPoint("CENTER", 0, 0)
			choice.row, choice.index = row, i
			choice:SetScript("OnClick", function(self)
				Choose(self.row, self.index)
				if GameTooltip:IsOwned(self) then ChoiceTip(self) end
			end)
			choice:SetScript("OnEnter", ChoiceTip)
			choice:SetScript("OnLeave", function() GameTooltip:Hide() end)
			list[i] = choice
		end
		return list
	end
	-- (The picked choice's color: Off red, CineMode blue, Always green.)
	local PICK_COLOR = { { 0.42, 0.13, 0.11 }, { 0.15, 0.3, 0.52 }, { 0.14, 0.42, 0.2 } }
	-- (fixed: the page's switch is another's, the HUD's say: no Off, which
	-- could never be clicked here; just CineMode and Always while it's on.)
	-- (row: the buttons' frame at a card's top right, its last at its right
	-- edge; a page with no ticks just Off and On.)
	local function PaintChoices(row)
		local list = row.choices
		local entry = row.entry
		if not entry then return end
		-- (Held off by the switch it's under: Off shown too, picked, greyed.)
		local first = entry.fixed and not entry.held and 2 or 1
		local pick = Picked(entry, row.ticks)
		local names = row.ticks and CHOICES_CINE or CHOICES_PLAIN
		local last = row.ticks and not row.ticks.cineOnly and 3 or 2
		for i = #list, 1, -1 do
			local choice = list[i]
			if i < first or i > last then
				choice:Hide()
			else
				choice:Show()
				choice.label:SetText(names[i])
				choice:SetWidth(math.max(38, math.ceil(choice.label:GetStringWidth()) + 16))
				choice:ClearAllPoints()
				if i == last then
					choice:SetPoint("RIGHT", row, "RIGHT", 0, 0)
				else
					choice:SetPoint("RIGHT", list[i + 1], "LEFT", 1, 0)
				end
				local on = i == pick
				if on then
					local color = PICK_COLOR[i]
					choice.bg:SetColorTexture(color[1], color[2], color[3], 1)
				else
					choice.bg:SetColorTexture(0.06, 0.06, 0.07, 1)
				end
				local tone = on and 1 or 0.7
				choice.label:SetTextColor(tone, tone, tone)
				choice.label:SetVertexColor(tone, tone, tone) -- (one on Forever)
				choice:SetAlpha(Inert(row, i) and (on and 0.7 or 0.35) or 1)
			end
		end
	end

	-- A card's Off, On (or CineMode) and Always (StylePages.lua's
	-- ns.MakeCardList's opts.control): its buttons in a frame at the card's
	-- top right, as wide as they can get for that page, so the card's text
	-- never runs under them. Made once with the card; Paint(state) as the
	-- tab's list is painted again (ns.HubCards' Refresh), state as
	-- ns.HubCardPages gives the page. Nil for a page with no switch: no dot.
	local cardStates -- (the tab's pages by name, as its list is first made)
	local function MakeControl(card, entry)
		local state = cardStates and cardStates[entry.open]
		if not (state and state.hasSwitch) then return nil end
		local box = CreateFrame("Frame", nil, card)
		box:SetHeight(SEG_H)
		box.ticks = TicksOf(state.name)
		box.choices = MakeChoices(box)
		-- (As wide as all its buttons: Off, then On, or CineMode and Always.)
		local names = box.ticks and CHOICES_CINE or CHOICES_PLAIN
		local last = box.ticks and not box.ticks.cineOnly and 3 or 2
		local width = 0
		for i = 1, last do
			box.choices[i].label:SetText(names[i])
			width = width + math.max(38, math.ceil(box.choices[i].label:GetStringWidth()) + 16) - 1
		end
		box:SetWidth(width + 1)
		function box.Paint(now)
			if not now then return end
			box.entry = now
			PaintChoices(box)
			-- (Off: its picture greyed, as the rows had it.)
			card.picture:SetDesaturated(not now.on)
			card.picture:SetAlpha(now.on and 1 or 0.6)
		end
		box.Paint(state)
		return box
	end

	-- The tab's hub: its pages as cards (ns.HubCards), its own General page
	-- first under no heading, then each band's under its heading. Each tab's
	-- made the first time it's picked and kept (frames are never freed), only
	-- painted again after: on a pick, as the page shows and after a click on
	-- one of its buttons. (Rows made again on every pick and show till
	-- 2026-12-06.) canvas.hubLists: the checks' (Tools/offline/hubcards.lua).
	canvas.hubLists = {}
	-- (After the Name Style warning's Turn off, its cards' Off and On again.)
	function ns.RefillOverview()
		if FillOverview and overview:IsVisible() then FillOverview() end
	end
	function FillOverview()
		if not ns.GetDB() then return end
		local index = math.min(picked, #SECTIONS)
		local section = SECTIONS[index]
		if not section then return end
		local list = canvas.hubLists[index]
		if list == nil and section[1] == "Overview" then
			-- (Not a hub: its own body, UI/OverviewPage.lua.)
			list = ns.MakeOverviewInto(overview, ns.lowHealthKit)
			list:SetPoint("TOPLEFT", overview, "TOPLEFT", 0, 0)
			list:SetPoint("TOPRIGHT", overview, "TOPRIGHT", 0, 0)
			canvas.hubLists[index] = list
			list.Refresh()
		elseif list == nil then
			local width = math.floor(overview:GetWidth() or 0)
			if width < 200 then width = 640 end
			cardStates = {}
			local pages = ns.HubCardPages(section[1]) or {}
			for _, page in ipairs(pages) do cardStates[page.name] = page end
			list = ns.HubCards(overview, section[1], nil, width, { control = MakeControl, key = "Cinematic:" .. section[1],
				first = true, bandFirst = section[1] == "Camera" and "Special Cams" or nil }) or false
			-- (Camera's Special Cams over Auto Cams, as on Camera > General: the
			-- user, 2026-12-07, "put special first like it is on the camera page".)
			cardStates = nil
			canvas.hubLists[index] = list
			if list then list:SetPoint("TOPLEFT", overview, "TOPLEFT", 0, 0) end
		elseif list then
			list.Refresh()
		end
		for i, each in pairs(canvas.hubLists) do
			if each then each:SetShown(i == index) end
		end
		overview:SetHeight(list and list:GetHeight() + 8 or 1)
		FitContentHeight(content)
	end

	-- (The page's intro, for its card's "?"; no "?" here, the title's gone.)
	content.introText = content.introText
		or L["How fast the UI fades and what brings it back while CineMode is on."]

	-- The Settings tab: one page (UI/SettingsPage.lua), Profile and Keybinds
	-- views of it. Search still finds its settings with a hub's tab shown, and
	-- a match opens this tab (ShowMatch's openSection).
	host = CreateFrame("Frame", nil, content)
	host:SetSize(ns.CARD_WIDTH, 1)
	host:SetPoint("TOPLEFT", tabsPanel, "BOTTOMLEFT", 8, -12)
	host.searchAlways = true
	host.openSection = function() PickTab(SETTINGS_TAB) end
	ns.MakeSettingsTab(host, content, canvas, host.openSection, panel)
	tabButtons[SETTINGS_TAB].canFlip = nil -- (no switch: nothing to turn off)
	-- "< Cinematic" over Settings and Favorites, back to the Overview. (Not over Settings' own views, Profile and
	-- Keybinds: they have "< Settings" there.)
	canvas.backLink = CreateFrame("Button", nil, content)
	canvas.backLink.searchSkip = true
	canvas.backLink.text = canvas.backLink:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	canvas.backLink.text:SetPoint("LEFT")
	canvas.backLink.text:SetText("< Cinematic")
	canvas.backLink:SetSize(math.ceil(canvas.backLink.text:GetStringWidth()) + 4, 22)
	canvas.backLink:SetPoint("TOPLEFT", tabsPanel, "BOTTOMLEFT", 8, -8)
	canvas.backLink:SetScript("OnClick", function() PickTab(1) end)
	canvas.backLink:SetScript("OnEnter", function(self) self.text:SetTextColor(1, 1, 1) end)
	canvas.backLink:SetScript("OnLeave", function(self) self.text:SetTextColor(1, 0.82, 0) end)
	function canvas.PlaceBack()
		local home = ns.settingsTab and ns.settingsTab.views.home
		local over = picked == SETTINGS_TAB + 1 or picked == SETTINGS_TAB and home ~= nil and home:IsShown()
		canvas.backLink:SetShown(over)
		host:SetPoint("TOPLEFT", tabsPanel, "BOTTOMLEFT", 8, over and -38 or -12)
	end
	if ns.settingsTab then
		ns.settingsTab.views.home:HookScript("OnShow", canvas.PlaceBack)
		ns.settingsTab.views.home:HookScript("OnHide", canvas.PlaceBack)
	end
	-- The Favorites tab (Favorites.lua's tiles, made now with the page; after
	-- the Settings tab's frame took everything made since the overview). Its
	-- tab shows while you have a favorite, or while it's the one open (your
	-- last one taken off there: it goes as you open another). Our own frames:
	-- the game's left list never changes (a line hidden in it cost a gamepad
	-- blocked line every page pick on Forever, run qb2ea).
	canvas.favHost = CreateFrame("Frame", nil, content)
	canvas.favHost:SetPoint("TOPLEFT", tabsPanel, "BOTTOMLEFT", 8, -38)
	canvas.favHost:SetPoint("RIGHT", content, "RIGHT", -16, 0)
	canvas.favHost:SetHeight(1)
	canvas.favHost.searchSkip = true -- (its tiles are places, not settings)
	canvas.favHost:Hide()
	tabButtons[SETTINGS_TAB + 1].canFlip = nil -- (no switch: nothing to turn off)
	canvas.favTab = tabButtons[SETTINGS_TAB + 1]
	canvas.settingsTab = tabButtons[SETTINGS_TAB] -- (Tools/offline/unloadedtab.lua: its gap)
	if ns.MakeFavoritesTab then
		ns.MakeFavoritesTab(ns.lowHealthKit, canvas.favHost, function() FitContentHeight(content) end)
	end
	-- (The Overview's Favorites line, there while you have one.)
	function canvas.favSync()
		local list = canvas.hubLists[1]
		if list and list.Refresh then
			list.Refresh()
			overview:SetHeight(list:GetHeight() + 8)
		end
	end
	-- A hub with no line (menu.inPage: Style) shown under its tab in the
	-- overview's place, at the page's full height; the page itself not
	-- scrolling then (the hub's pages scroll). Picking a tab, its own too,
	-- brings the overview back. (canvas.hubIn: the hub's name while shown.)
	-- (On the page's frame, not its scrolling content: the page's whole width,
	-- as the hub had on its own line; in the content it was 8 px and the
	-- scroll bar narrower, Menu Lab's past-the-edge findings on every Style
	-- page. Its top where the tabs' line is with the page at its top, which it
	-- stays at: with the overview hidden the page is shorter than its view.)
	canvas.hubHolder = CreateFrame("Frame", nil, canvas)
	canvas.hubHolder:SetPoint("TOPLEFT", canvas, "TOPLEFT", 0,
		-(4 + 16 + HEADER_H + 1 + 4)) -- (the scroll's inset, the header, a gap)
	canvas.hubHolder:SetPoint("BOTTOMRIGHT", canvas, "BOTTOMRIGHT", 0, 0)
	canvas.hubHolder:SetFrameLevel(canvas.scroll:GetFrameLevel() + 2)
	canvas.hubHolder.searchSkip = true -- (its pages are searched as their own)
	canvas.hubHolder:Hide()
	function canvas.HideHubIn()
		if not canvas.hubIn then return end
		menu.HubFrameOut(canvas.hubIn, canvas.hubHolder)
		canvas.hubIn = nil
		canvas.hubHolder:Hide()
		overview:SetShown(picked < SETTINGS_TAB)
	end
	-- (The page left (another page picked, the window shut): the hub put away,
	-- so the Cinematic page opens on its overview next, as a click on its line
	-- or a path's Cinematic means.)
	canvas:HookScript("OnHide", canvas.HideHubIn)
	function canvas.ShowHubIn(hubName)
		local index
		for i, section in ipairs(SECTIONS) do
			if section[1] == hubName then index = i end
		end
		if not index then return false end
		PickTab(index)
		canvas.hubHolder:Show()
		if not menu.HubFrameInto(hubName, canvas.hubHolder) then
			canvas.hubHolder:Hide()
			return false
		end
		canvas.hubIn = hubName
		overview:Hide()
		canvas.scroll:SetVerticalScroll(0)
		FitContentHeight(content)
		return true
	end
	function PickTab(i)
		canvas.HideHubIn()
		picked = i
		canvas.favSync()
		ShowTab(i)
		overview:SetShown(i < SETTINGS_TAB)
		host:SetShown(i == SETTINGS_TAB)
		canvas.favHost:SetShown(i == SETTINGS_TAB + 1)
		title:SetShown(i == SETTINGS_TAB)
		canvas.PlaceBack()
		-- (Reset page: the Settings tab's alone, the only one with settings; in
		-- "..." since 2026-12-06, canvas.pageBar's reset.)
		if i < SETTINGS_TAB and ns.Flag(canvas:IsVisible()) then FillOverview() end
		FitContentHeight(content)
		C_Timer.After(0, function() FitContentHeight(content) end)
	end
	canvas.showFavorites = function() PickTab(SETTINGS_TAB + 1) end
	-- (Another page picked in the left list: Cinematic opens on its Overview next. The window shut: where it was.)
	-- (Asked a frame later: the game's window hides and shows its last page as it opens, SettingsPanel's OnShow, so a
	-- link to Settings, Profile or Keybinds ended on the Overview: run q65bd.)
	local function LeftForAnother()
		if picked ~= 1 and ns.Flag(SettingsPanel and SettingsPanel:IsShown()) and not ns.Flag(canvas:IsVisible()) then
			PickTab(1)
		end
	end
	canvas:HookScript("OnHide", function()
		if picked ~= 1 then C_Timer.After(0, LeftForAnother) end
	end)
	-- (The checks': Tools/offline/hubcards.lua, /cine debug favstars.)
	canvas.PickTab, canvas.hubSections, canvas.hubFlip = PickTab, SECTIONS, FlipHub
	canvas.tabButtonsOf = tabButtons -- (Tools/offline/overview.lua: which tabs show)
	PickTab(picked)

	canvas:SetScript("OnShow", PageShown(function()
		Refresh()
		if picked < SETTINGS_TAB and not canvas.hubIn then FillOverview() end
	end, content))
	end
	local MakeReveal = lazyPages.Add(canvas, "CineMode", MakeBody)
	canvas:Hide()
	-- The main page, top of Cinematic's list (no CineMode line of its own:
	-- ns.OpenOptions("CineMode") lands here). First in the search's pages.
	table.insert(searchPages, 1, { name = L["CineMode"], key = "CineMode", canvas = canvas })
	ns.WatchSettingsCanvas(canvas)
	ns.settingsCanvases = ns.settingsCanvases or {}
	ns.settingsCanvases.CineMode = canvas
	-- (Back on the main page: the key opens there next. Cinematic_ToggleSettings)
	CreateFrame("Frame", nil, canvas):SetScript("OnShow", function() ns.lastOptionsPage = nil end)
	if Settings and Settings.RegisterCanvasLayoutCategory then
		category = Settings.RegisterCanvasLayoutCategory(canvas, "Cinematic")
		Settings.RegisterAddOnCategory(category)
		ns.settingsCategory = category -- (BlockedLineTest's control step)
	elseif InterfaceOptions_AddCategory then
		InterfaceOptions_AddCategory(canvas)
	end
	-- (The welcome window's See Profile: the CineMode page on its first tab,
	-- made first.)
	function ns.OpenCineModeOverview()
		-- (Its build stopped partway, these do nothing: lazyPages.PutBack.)
		if not MakeReveal("the welcome window") then return end
		PickTab(1)
		ns.OpenOptions("CineMode")
	end
	-- (The Overview page's "Fading..." link: the Cinematic page at its Settings
	-- tab, made first. The fading sliders stay there for now.)
	function ns.OpenCineModeSettings()
		if not MakeReveal("the Overview's fading link") then return end
		PickTab(#(canvas.hubSections or {}) + 1) -- (the tab after the hubs': Settings)
		if ns.settingsTab then ns.settingsTab.Show("home") end
		ns.OpenOptions("CineMode")
	end
	-- (A left-out part's page asked for, ns.OpenOptions: Settings > Unloaded
	-- picked, made first; the page opens after. None left out: no tab.)
	function ns.ShowUnloadedTab()
		if not MakeReveal("a left-out part's page") then return end
		if canvas.showUnloaded then canvas.showUnloaded() end
	end
	-- (The Profiles page asked for (a link, a favorite, /cine): Settings > Profiles.)
	function ns.ShowProfilesTab()
		if not MakeReveal("the Profiles tab") then return end
		if canvas.showProfiles then canvas.showProfiles() end
	end
	-- (A hub with no line (menu.inPage: Style) or one of its pages asked for,
	-- ns.OpenOptions: the Cinematic page at its tab, the hub in it, made first.)
	function ns.ShowHubInPage(hubName)
		if not MakeReveal("the " .. tostring(hubName) .. " hub") then return false end
		return canvas.ShowHubIn and canvas.ShowHubIn(hubName) or false
	end
	-- (Whether that hub shows in the page now: the tests'.)
	function ns.HubInPage() return canvas.hubIn end
	-- (A hub's tab with its overview: the in-page hub's path's Cinematic step.)
	-- (The hubs' own tabs are hidden since 325e8c4b: the Overview, tab 1, is the
	-- one tab that shows, so the way back lands there, never on the hub's hidden
	-- tab with its old card list under no lit tab. hubName stays: the callers
	-- name the hub they came from.)
	function ns.ShowHubTab(hubName)
		if not MakeReveal("the " .. tostring(hubName) .. " tab") then return end
		if canvas.PickTab then canvas.PickTab(1) end
	end
	-- (The Keybinds page asked for (a link, a favorite, /cine): Settings > Keybinds.)
	function ns.ShowKeybindsTab()
		if not MakeReveal("the Keybinds tab") then return end
		if canvas.showKeybinds then canvas.showKeybinds() end
	end
	-- (Favorites asked for (a link, "..." menu's Edit favorites, /cine): its tab,
	-- the page made first.)
	function ns.ShowFavoritesTab()
		if not MakeReveal("the Favorites tab") then return end
		if canvas.showFavorites then canvas.showFavorites() end
	end
	-- (A favorite added or taken off: its tab shown or not, once the page is
	-- made; made later, it reads them then.)
	function ns.FavoritesTabSync()
		if canvas.favSync then canvas.favSync() end
	end
	function ns.FavoritesTabButton() return canvas.favTab end -- (the tests')
end

-- Slow zoom controls for one profile (idleZoom* or taxiZoom*), stacked under
-- `anchor` (a checkbox). Returns the last control, for anchoring below it.
local function BuildZoomControls(parent, stack, prefix)
	local function key(name) return prefix .. name end

	stack:Add(Check(parent, key("Random"), L["Random zoom in and out"],
		L["Keeps drifting to new random distances after the first pull-back."]), "check")

	local zoomDistance = stack:Add(Slider(parent, key("Distance"), L["Zoom out up to"], 1, 40, 1, L["%d yards"]), "slider")
	Tooltip(zoomDistance, L["How far past your own zoom the camera pulls back (the first move always " ..
		"goes this far)."])

	local zoomIn = stack:Add(Slider(parent, key("In"), L["Zoom in up to"], 0, 10, 1, L["%d yards"]), "slider")
	Tooltip(zoomIn, L["How much closer than your own zoom the random zoom may come."])

	stack:Add(Slider(parent, key("Time"), L["Each zoom takes"], 5, 60, 1, L["%d sec"]), "slider")

	local zoomEase = stack:Add(Slider(parent, key("Ease"), L["Zoom ease in/out"], 10, 50, 5, "%d%%", 100), "slider")
	Tooltip(zoomEase, L["How much of each zoom is spent speeding up and slowing down."])

	local zoomPause = stack:Add(Slider(parent, key("Pause"), L["Pause between zooms"], 0, 60, 1, L["%d sec"]), "slider")
	Tooltip(zoomPause, L["Random zoom only."])

	local zoomPauseVary = stack:Add(Slider(parent, key("PauseVary"), L["Pause varies by up to"], 0, 30, 0.5,
		L["%.1f sec"]), "slider")
	Tooltip(zoomPauseVary, L["Each pause varies at random by up to this much."])

	stack:Add(Check(parent, key("PastMax"), L["Allow zooming past your maximum"],
		L["Raises the game's max camera distance while pulled back."]), "check")
end

-- The camera modes' switch, on the Cameras page: off, no camera mode
-- starts, Shoulder Cam lets go, and it and the Camera Settings page grey out.
local function CameraModesSwitch(content, anchor)
	return PageSwitch(content, "cameraModes", L["Enable Cameras"],
		L["Lets the cameras start as the rows below say."], anchor, function()
			if ns.ApplyShoulderCam then ns.ApplyShoulderCam() end
		end)
end

-- Camera rotation settings, built once per profile (taxiOrbit* for flights,
-- idleOrbit* for standing still), each on its own sub-page.
-- Rotation controls for a camera's fixed style: "sweep" (steady sweeps: the
-- AFK camera) or "back" (sways from side to side: flights, RP walk).
local function BuildRotationControls(container, stack, prefix, style)
	local function key(name) return prefix .. name end

	if style == "sweep" then
		local orbitRight = stack:Add(Check(container, key("Right"), L["Turn clockwise"],
			L["Sweeps turn the other way."]), "check")

		if prefix == "idleOrbit" then
			stack:Add(Check(container, key("RandomDir"), L["Random direction"],
				L["Each time, the camera picks clockwise or counterclockwise at random."], function(value)
					ns.GetDB()[key("RandomDir")] = value
					Refresh()
				end), "check")
			GreyUnless(orbitRight, function(db) return not db[key("RandomDir")] end)
		end

		local orbitStep = stack:Add(Slider(container, key("Step"), L["Turn per sweep"], 10, 90, 5, "%d°"), "slider")
		Tooltip(orbitStep, L["How far each sweep turns, always the same way, staying level."])

		local orbitSpeed = stack:Add(Slider(container, key("Speed"), L["Turn speed"], 1, 45, 1, "%d°/sec"), "slider")
		Tooltip(orbitSpeed, L["Top speed in the middle of a sweep."])
	else
		local minChange = stack:Add(Slider(container, key("MinChange"), L["Minimum change"], 10, 120, 5, "%d°"), "slider")
		Tooltip(minChange, L["Each new angle is at least this many degrees from the last."])

		local backArc = stack:Add(Slider(container, key("BackArc"), L["Sway either side"], 0, 90, 5, "%d°"), "slider")
		Tooltip(backArc, L["How far the camera may sway to either side."])

		local pitchUp = stack:Add(Slider(container, key("PitchUp"), L["Tilt up as far as"], 0, 45, 5, "%d°"), "slider")
		Tooltip(pitchUp, L["Each move also tilts the camera to a random angle between these limits."])

		local pitchDown = stack:Add(Slider(container, key("PitchDown"), L["Tilt down as far as"], 0, 45, 5, "%d°"), "slider")
		Tooltip(pitchDown, L["How far below level a move may tilt."])

		if prefix == "runOrbit" then
			local pitchFloor = stack:Add(Slider(container, key("PitchFloor"), L["Lowest tilt"], 0, 45, 1, "%d°"), "slider")
			Tooltip(pitchFloor, L["The camera never tilts more than this far below where it started."])
		end

		local moveTime = stack:Add(Slider(container, key("MoveTime"), L["Each move takes"], 1, 20, 0.5, L["%.1f sec"]), "slider")
		Tooltip(moveTime, L["How long each move takes, however far it goes."])
	end

	local ease = stack:Add(Slider(container, key("Ease"), L["Ease in/out"], 10, 50, 5, "%d%%", 100), "slider")
	Tooltip(ease, L["How much of each move is spent speeding up and slowing down."])

	local orbitPause = stack:Add(Slider(container, key("Pause"), L["Pause between moves"], 0, 60, 0.5, L["%.1f sec"]), "slider")
	if style == "sweep" then
		Tooltip(orbitPause, L["How long the camera rests between sweeps."])
	else
		Tooltip(orbitPause, L["How long the camera rests between moves."])
	end

	stack:Add(Check(container, key("Drift"), L["Keep drifting during pauses"],
		style == "sweep"
			and L["Instead of stopping between sweeps, the camera keeps creeping slowly the same way."]
			or L["Instead of stopping between moves, the camera keeps creeping slowly back toward " ..
				"the middle."]), "check")

	stack:Add(Slider(container, key("DriftSpeed"), L["Drift speed"], 0.5, 5, 0.5, "%.1f°/sec"), "slider")
end


-- The places a "Turn ... off in" list covers, in the same order and with the
-- same names everywhere: Open world (where a list has it), Cities, Dungeons,
-- Raids, PvP, then the groups (Party, Raid group).
local PLACES = {
	{ "Cities", L["Cities"] }, { "Dungeons", L["Dungeons"] },
	{ "Raids", L["Raids"] }, { "PvP", L["PvP"] },
}

-- The Camera Settings page: the camera settings no Scripts page step uses
-- yet, a folder tab for each camera that still has some (cameras whose
-- settings have all moved get none). Each camera is laid out on its
-- section's body as it once was on a page of its own; CameraSection gives
-- the body and the title to build under. The tab last picked is kept across
-- reloads (SectionState, its id "Camera Settings/tab", open the camera's key).
local SECTION_HEADER = 30 -- height of a section's name row
local SECTION_GAP = 6
-- In order: { frame, body, icon, reset, name, key, open }. cameraSections.focus: the
-- one camera shown (its icon picked in the Camera hub), open, the rest hidden.
-- cameraSections.tabs: the folder tabs (panel, tab buttons, Show), once made.
local cameraSections = {}
local cameraSettingsContent, cameraSettingsTop -- the page's content, and what the first section goes under
local cameraTabPicked = { id = "Camera Settings/tab", open = false }

-- Whether a section still has settings of its own (not all on the Scripts page).
local function SectionHasSettings(section)
	local moved = movedFrom[section.body]
	return not moved or moved.left == true
end

local function LayoutCameraSections()
	local focus, tabs = cameraSections.focus, cameraSections.tabs
	-- (one camera on its own: its name row is the page's title)
	cameraSettingsTop:SetShown(not focus)
	cameraSettingsTop.title:SetShown(not focus)
	-- In tabs: the one picked (the first with settings, if none is yet).
	local picked
	if tabs and not focus then
		SectionState.Restore(cameraTabPicked)
		local first, saved
		for i, section in ipairs(cameraSections) do
			local has = SectionHasSettings(section)
			tabs.buttons[i]:SetShown(has)
			if has then
				first = first or section
				if section.key == cameraTabPicked.open then saved = section end
			end
		end
		picked = saved or first
		tabs.panel:SetShown(picked ~= nil)
		tabs.empty:SetShown(picked == nil)
		for i, section in ipairs(cameraSections) do
			if section == picked then tabs.Show(i) end
		end
	else
		if tabs then
			tabs.panel:Hide()
			tabs.empty:Hide()
			for _, button in ipairs(tabs.buttons) do button:Hide() end
		end
	end
	local above
	for _, section in ipairs(cameraSections) do
		SectionState.Restore(section)
		local shown, open
		if tabs and not focus then
			shown, open = section == picked, section == picked
		else
			shown, open = not focus or focus == section, section.open or focus == section
		end
		section.frame:SetShown(shown)
		if shown then
			section.frame:ClearAllPoints()
			if tabs and not focus then
				section.frame:SetPoint("TOPLEFT", tabs.panel, "TOPLEFT", 30, -12)
				section.frame:SetPoint("RIGHT", tabs.panel, "RIGHT", -12, 0)
			else
				if above then
					section.frame:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -SECTION_GAP)
				elseif focus then
					section.frame:SetPoint("TOPLEFT", cameraSettingsContent, "TOPLEFT", 16, -12)
				else
					section.frame:SetPoint("TOPLEFT", cameraSettingsTop, "BOTTOMLEFT", 0, -16)
				end
				section.frame:SetPoint("RIGHT", cameraSettingsContent, "RIGHT", -16, 0)
			end
			above = section.frame
		end
		section.body:SetShown(open)
		local height = SECTION_HEADER
		if open then
			height = math.max(height, (ContentDepth(section.body) or 0) + 12)
		end
		section.frame:SetHeight(height)
		if tabs and not focus and section == picked then
			tabs.panel:SetHeight(height + 24)
		end
		section.icon:SetTexture(open and "Interface\\Buttons\\UI-MinusButton-Up"
			or "Interface\\Buttons\\UI-PlusButton-Up")
		-- (on its own or in a tab: it can't close; on its own the hub's Reset
		-- page resets it)
		section.icon:SetShown(not focus and not tabs)
		section.reset:SetShown(not focus)
		if section.test then
			section.test:ClearAllPoints()
			if focus then
				section.test:SetPoint("RIGHT", section.reset:GetParent(), "RIGHT", -6, 0)
			else
				section.test:SetPoint("RIGHT", section.reset, "LEFT", -6, 0)
			end
		end
	end
	if cameraSettingsContent then
		FitContentHeight(cameraSettingsContent)
	end
end

-- (Laid out again next frame too, once the opened settings have settled.)
local function RelayoutCameraSections()
	LayoutCameraSections()
	C_Timer.After(0, LayoutCameraSections)
end

StaticPopupDialogs.CINEMATIC_RESET_SECTION = {
	text = L["Put this camera's settings back to your profile's defaults?"],
	button1 = YES, button2 = NO,
	OnAccept = function(_, content) ResetPage(content) end,
	timeout = 0, whileDead = true, hideOnEscape = true,
}

-- A new section at the bottom of the Camera Settings page: its body (where
-- the camera's settings go) and an anchor where its title used to be (the
-- title itself is in the name row). key: its name in English, for what's
-- remembered of it.
local function CameraSection(name, key)
	local section = { open = false, id = "Camera Settings/" .. key, key = key }
	local frame = CreateFrame("Frame", nil, cameraSettingsContent)
	local previous = cameraSections[#cameraSections]
	if previous then
		frame:SetPoint("TOPLEFT", previous.frame, "BOTTOMLEFT", 0, -SECTION_GAP)
	else
		frame:SetPoint("TOPLEFT", cameraSettingsTop, "BOTTOMLEFT", 0, -16)
	end
	frame:SetPoint("RIGHT", cameraSettingsContent, "RIGHT", -16, 0)
	frame:SetHeight(SECTION_HEADER)

	local body = CreateFrame("Frame", nil, frame)
	body:SetPoint("TOPLEFT")
	body:SetPoint("TOPRIGHT")
	body:SetHeight(1)
	body:Hide()
	body.searchAlways = true
	SetSection(body, name, true)

	-- The name row: click to open or close (the +/- sits in the page margin).
	local header = CreateFrame("Button", nil, frame)
	header:SetPoint("TOPLEFT", -18, 0)
	header:SetPoint("TOPRIGHT")
	header:SetHeight(SECTION_HEADER)
	header:SetFrameLevel(body:GetFrameLevel() + 5)
	local band = header:CreateTexture(nil, "BACKGROUND")
	band:SetAllPoints()
	band:SetColorTexture(1, 1, 1, 0.05)
	local hover = header:CreateTexture(nil, "HIGHLIGHT")
	hover:SetAllPoints()
	hover:SetColorTexture(1, 0.82, 0, 0.08)
	local icon = header:CreateTexture(nil, "ARTWORK")
	icon:SetSize(14, 14)
	icon:SetPoint("LEFT", header, "LEFT", 1, 0)
	local title = Label(header, "GameFontNormalLarge", name)
	title:SetPoint("LEFT", header, "LEFT", 18, 0)
	header:SetScript("OnClick", function()
		if cameraSections.focus or cameraSections.tabs then return end
		SectionState.Save(section, not section.open)
		RelayoutCameraSections()
	end)

	local reset = ns.PanelButton(header)
	reset:SetSize(90, 20)
	reset:SetPoint("RIGHT", header, "RIGHT", -6, 0)
	reset:SetText(L["Reset"])
	reset.searchSkip = true
	Tooltip(reset, L["Puts this camera's settings back to your profile's values."])
	reset:SetScript("OnClick", function()
		ns.ShowPopup("CINEMATIC_RESET_SECTION", nil, nil, body)
	end)

	-- Test: runs the camera for a while (CameraTests.lua), Stop with the
	-- seconds left meanwhile. (Placed by LayoutCameraSections: left of Reset, or
	-- at the row's end in the Camera hub, where Reset is the hub's own.)
	local testKey
	for k in pairs(ns.CAMERA_TESTS or {}) do
		if k == key or L[k] == key then testKey = k end
	end
	if testKey then
		local test = ns.PanelButton(header)
		test:SetSize(90, 20)
		test:SetPoint("RIGHT", reset, "LEFT", -6, 0)
		test:SetText(L["Test"])
		test.searchSkip = true
		Tooltip(test, ns.CAMERA_TESTS[testKey].tip and L[ns.CAMERA_TESTS[testKey].tip]
			or L["Runs this camera for 30 seconds where you stand."])
		test:SetScript("OnClick", function()
			if ns.CameraTestLeft(testKey) then
				ns.CameraTestStop()
			else
				ns.CameraTestStart(testKey)
			end
		end)
		local wait = 0
		ns.SetOnUpdate(test, function(self, elapsed)
			wait = wait - elapsed
			if wait > 0 then return end
			wait = 0.2
			local left = ns.CameraTestLeft(testKey)
			self:SetText(left and L["Stop (%d)"]:format(math.ceil(left)) or L["Test"])
		end)
		section.test = test
	end

	-- (Search: a setting found in here opens the section first, or in the
	-- Camera hub picks its icon.)
	function body.openSection()
		if section.selectTab then
			section.selectTab()
		elseif cameraSections.tabs then
			SectionState.Save(cameraTabPicked, section.key)
			RelayoutCameraSections()
		elseif not section.open then
			SectionState.Save(section, true)
			RelayoutCameraSections()
		end
	end
	section.frame, section.body, section.icon, section.reset, section.name = frame, body, icon, reset, name
	cameraSections[#cameraSections + 1] = section
	local anchor = body:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	anchor:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -SECTION_HEADER + 2)
	anchor:SetSize(1, 1)
	-- (The settings its cameras' script pages have are left out
	-- here, see Stack. Its cameras' script ids: CameraScripts.lua.)
	movedFrom[body] = ns.CameraSectionMoved and ns.CameraSectionMoved(key) or nil
	return body, anchor, title
end

-- Every camera mode's page is laid out the same way:
--   Starting (full width): opts.top's own section first if any, then
--     starting cinematic mode straight away, the
--     mode's own starting options (opts.start), the wait after combat and the
--     pause after you move the camera.
--   Then, in one column, each slider on one line with its name: Rotation
--     (and opts.rotationExtras), Zoom (and opts.zoomExtras), the mode's own
--     sections (opts.extras: Height, Turning, Fly-bys, Landing), Depth of field.
-- The opts functions take (content, stack) and add their controls to it.
-- The Death, Quest, Tele and Chat Cam sections follow the same layout by hand.
local ZOOM_TIP = L["The camera slowly pulls back, then drifts in and out."]
local INPUT_PAUSE_TIP = L["After you move the camera yourself, it waits this long before carrying on."]

local function CreateCameraModePanel(opts)
	local content, top, title = CameraSection(L[opts.name], opts.name)

	local subtitle = PageIntro(content, title, opts.description, top)

	local stack = Stack(subtitle, "label", true)
	if opts.top then
		opts.top(content, stack)
	end

	stack:Header(content, L["Starting"])
	if opts.start then
		opts.start(content, stack)
	end
	local inputPause = stack:Add(Slider(content, opts.inputPauseKey, L["Pause after you move the camera"],
		0, 60, 0.5, L["%.1f sec"]), "slider")
	Tooltip(inputPause, INPUT_PAUSE_TIP .. (opts.inputPauseTip and (" " .. opts.inputPauseTip) or ""))

	stack:Header(content, L["Rotation"])
	stack:Add(Check(content, opts.orbitPrefix, opts.rotateLabel, opts.rotateTip), "check")
	BuildRotationControls(content, stack, opts.orbitPrefix, opts.style)
	if opts.rotationExtras then
		opts.rotationExtras(content, stack)
	end

	stack:Header(content, L["Zoom"])
	stack:Add(Check(content, opts.zoomPrefix, L["Slowly zoom"], opts.zoomTip or ZOOM_TIP), "check")
	BuildZoomControls(content, stack, opts.zoomPrefix)
	if opts.zoomExtras then
		opts.zoomExtras(content, stack)
	end

	if opts.extras then
		opts.extras(content, stack)
	end
	-- (Its Depth of field section's Edge haze gone 2026-11-23: one Haze
	-- strength on the Visual Effects page for every camera.)
end

-- The "Height" section of a camera mode's page: how far it lowers the camera.
local function HeightExtras(key, minV, maxV, tip)
	return function(content, stack)
		stack:Header(content, L["Height"])
		local level = stack:Add(Slider(content, key, L["Lower the camera"], minV, maxV, 5, "%d°"), "slider")
		Tooltip(level, tip)
	end
end

-- The "Turning" section of a travel mode's page (RP walk, auto-run).
-- A comma-separated list setting in an edit box (saved as you leave it).
local function ListBox(parent, key, width, tip, onSave)
	RecordKey(parent, key)
	local box = ns.SkinEditBox(CreateFrame("EditBox", nil, parent, "InputBoxTemplate"))
	box:SetSize(width, 20)
	box:SetAutoFocus(false)
	local function Save(self)
		ns.GetDB()[key] = self:GetText()
		if onSave then onSave() end
	end
	box:SetScript("OnEnterPressed", function(self) Save(self) self:ClearFocus() end)
	box:SetScript("OnEditFocusLost", Save)
	box:SetScript("OnEscapePressed", function(self)
		self:SetText(ns.GetDB()[key] or "")
		self:ClearFocus()
	end)
	box.Refresh = function(self)
		if not self:HasFocus() then self:SetText(ns.GetDB()[key] or "") end
	end
	controls[#controls + 1] = box
	Tooltip(box, tip)
	return box
end

-- Each event's tip (the Cameras page's rows).
local EVENT_TIPS = {
	Campfire = L["Standing or sitting still with any of the buffs listed below (like Welcoming Campfire)."],
	Sit = L["Doing the emote or pressing the sit key."],
	SitButton = L["Clicking Sit, Kneel or Lie down on the campfire card, or its fire button (Emote Vision)."],
	Sleep = L["Doing the emote, until you move or jump."],
	Dance = L["Doing the emote, until you move or jump."],
	Kneel = L["Doing the emote, until you move or jump."],
	Chair = L["Right-clicking a seat to sit on it."],
	Weapon = L["Unsheathing your weapon with your Sheathe key out of combat."],
	Hearth = L["Casting your Hearthstone."],
	Teleport = L["Casting a teleport spell."],
	Logout = L["Logging out where the game counts down first."],
	Stare = L["Doing the emote while standing still."],
	Fishing = L["Casting Fishing, until you move or jump."],
	AFK = L["Being flagged AFK."],
	Still = L["Standing still for the time below with nothing else going on."],
	Flight = L["Taking off on a flight path."],
	Quest = L["Talking to a quest giver."],
	QuestGossip = L["Talking to an NPC about a quest step."],
}
local function CreateFlightPanel()
	CreateCameraModePanel({
		name = L["Flight Cam"],
		description = L["On flight paths, the camera sways side to side with an occasional fly-by."],
		start = function(content, stack)
			stack:Add(Check(content, "dropTargetOnFlights", L["Drop your target at takeoff"],
				L["Your target's frames fade until you pick a new target or land."]), "check")
		end,
		inputPauseKey = "taxiInputPause",
		orbitPrefix = "taxiOrbit", style = "back",
		rotateLabel = L["Sway from side to side"],
		rotateTip = L["The camera sways from side to side around where it started."],
		extras = function(content, stack)
			stack:Header(content, L["Fly-bys"])
			stack:Add(Check(content, "taxiFlyBy", L["Random fly-bys"],
				L["Now and then the camera turns around to look back past you."]), "check")
			stack:Add(Check(content, "flyByLook", L["Do /look as a fly-by starts"],
				L["Your character does /look as a fly-by starts, which players nearby see."]), "check")
			local every = stack:Add(Slider(content, "taxiFlyByEvery", L["About one every"], 30, 300, 10, L["%d sec"]), "slider")
			Tooltip(every, L["About one fly-by per this many seconds of flight."])
			local from = stack:Add(Slider(content, "taxiFlyByFrom", L["Not before"], 0, 100, 5, L["%d%% of the way"]), "slider")
			Tooltip(from, L["Keeps random fly-bys away from takeoff."])
			local to = stack:Add(Slider(content, "taxiFlyByTo", L["Not after"], 0, 100, 5, L["%d%% of the way"]), "slider")
			Tooltip(to, L["Keeps random fly-bys away from landing (and the settle before it)."])
			local angle = stack:Add(Slider(content, "flyByAngle", L["Turn round"], 90, 180, 5, "%d°"), "slider")
			Tooltip(angle, L["How far the camera turns around, where 180 looks straight back at you."])
			local turnTime = stack:Add(Slider(content, "flyByTurnTime", L["Turn round takes"], 3, 20, 1, L["%d sec"]), "slider")
			Tooltip(turnTime, L["How long the turn around takes, speeding up and slowing down."])
			stack:Add(Slider(content, "flyByHold", L["Look back for"], 0, 20, 1, L["%d sec"]), "slider")
			stack:Add(Slider(content, "flyByBackTime", L["Turn back takes"], 3, 20, 1, L["%d sec"]), "slider")

			stack:Header(content, L["Landing"])
			stack:Add(Check(content, "taxiSettle", L["Turn back before landing"],
				L["Before you land, the camera turns back to where it was at takeoff."]), "check")
			stack:Add(Check(content, "taxiLandZoom", L["Put the zoom back when you land"],
				L["As you land, the camera zooms back to the zoom you had at takeoff."]), "check")
			local settleLead = stack:Add(Slider(content, "taxiSettleLead", L["Turned back by"], 2, 20, 1,
				L["%d sec before landing"]), "slider")
			Tooltip(settleLead, L["How long before landing the camera has settled."])
		end,
		zoomPrefix = "taxiZoom",
	})
end

local function CreateStandingPanel()
	CreateCameraModePanel({
		name = L["AFK Cam"],
		description = L["When you stand still a while or go AFK, the camera slowly circles your character."],
		inputPauseKey = "idleInputPause",
		orbitPrefix = "idleOrbit", style = "sweep",
		rotateLabel = L["Sweep around you"],
		rotateTip = L["The camera sweeps around your character, pausing between sweeps."],
		zoomPrefix = "idleZoom",
	})
end

local function CreateAutoRunPanel()
	CreateCameraModePanel({
		name = L["Auto-run Cam"],
		description = L["While you auto-run, the camera follows along until you stop or steer."],
		inputPauseKey = "runInputPause",
		orbitPrefix = "runOrbit", style = "back",
		rotateLabel = L["Sway from side to side"],
		rotateTip = L["The camera sways slowly from side to side around where it started, pausing between moves."],
		zoomPrefix = "runZoom",
		zoomTip = L["The camera eases out a little, then drifts in and out."],
	})
end

local function CreateCozyPanel()
	CreateCameraModePanel({
		name = L["Cozy Cam"],
		description = L["When you rest, sit or dance, the camera slowly turns to face you and eases in."],
		inputPauseKey = "cozyInputPause",
		orbitPrefix = "cozyOrbit", style = "back",
		rotateLabel = L["Sway from side to side"],
		rotateTip = L["Once it has turned halfway around, the camera sways slowly from side to side."],
		extras = HeightExtras("cozyLevel", -30, 80, L["How far the camera comes down toward the ground as it turns."]),
		zoomPrefix = "cozyZoom",
		zoomTip = L["The camera eases in close, then drifts a little in and out."],
		zoomExtras = function(content, stack)
			local close = stack:Add(Slider(content, "cozyZoomClose", L["Zoom in to about"], 2, 20, 0.5,
				L["%.1f yards"]), "slider")
			Tooltip(close, L["The close-up distance the cozy camera zooms in to."])
		end,
	})
end

local function CreateVistaPanel()
	CreateCameraModePanel({
		name = L["Vista Cam"],
		description = L["When you /stare at the view, the camera sways very slightly from where it is."],
		inputPauseKey = "vistaInputPause",
		orbitPrefix = "vistaOrbit", style = "back",
		rotateLabel = L["Sway from side to side"],
		rotateTip = L["The camera sways very slightly from side to side."],
		extras = HeightExtras("vistaLevel", -30, 45, L["How much lower the camera sways, to look out across the view."]),
		zoomPrefix = "vistaZoom",
		zoomTip = L["The camera eases out a little, then drifts slowly in and out."],
	})
end

local function CreateFishPanel()
	CreateCameraModePanel({
		name = L["Fish Cam"],
		description = L["While you fish, the camera sways a little and keeps your bobber in view."],
		inputPauseKey = "fishInputPause",
		orbitPrefix = "fishOrbit", style = "back",
		rotateLabel = L["Sway from side to side"],
		rotateTip = L["The camera sways a little from side to side."],
		extras = HeightExtras("fishLevel", -30, 45, L["How much lower the camera sways, to look out across the water."]),
		zoomPrefix = "fishZoom",
		zoomTip = L["The camera eases out a little, then drifts slowly in and out."],
	})
end

local function CreateWalkPanel()
	CreateCameraModePanel({
		name = L["RP Walk Cam"],
		description = L["While you auto-walk, the camera drifts slowly along with you."],
		inputPauseKey = "walkInputPause",
		inputPauseTip = L["Keep it short, so it's back in time if you need to steer."],
		orbitPrefix = "walkOrbit", style = "back",
		rotateLabel = L["Sway from side to side"],
		rotateTip = L["The camera sways slowly from side to side around where it started, pausing between moves."],
		zoomPrefix = "walkZoom",
		zoomTip = L["The camera eases out a little, then drifts in and out."],
	})
end

-- Not a CreateCameraModePanel page (no sway, zoom profile or music switch of
-- its own), but laid out the same way.
local function CreateDeathPanel()
	local content, top, title = CameraSection(L["Death Cam"], "Death Cam")
	local subtitle = PageIntro(content, title, L["When you die, the camera slowly circles your body until you release or are revived."], top)
	-- (On or off, and its song, are the Die row's camera and Music on the Cameras page.)
	local function IfOn() return ns.TriggerAnyRow("Death") end

	local stack = Stack(subtitle, "label", true)
	-- (The death banner, "YOU DIED" across the screen: the Cards page's Death now.)
	if ns.CardsLink then stack:Add(ns.CardsLink(content, L["The death banner:"], "death"), "label") end -- (Visions left out: none)

	stack:Header(content, L["Starting"])
	local delay = stack:Add(Slider(content, "deathOrbitDelay", L["Start after"], 0, 10, 0.5, L["%.1f sec"]), "slider")
	Tooltip(delay, L["How long after you die before the camera starts turning."])
	GreyUnless(delay, IfOn)
	local afterBoss = stack:Add(Check(content, "deathAfterBoss", L["Wait for boss fights to end"],
		L["If you die in a boss fight, the death camera waits for it to end."]), "check")
	GreyUnless(afterBoss, IfOn)
	local selfRes = stack:Add(Check(content, "deathOffWithSelfRes", L["Not with a soulstone or Reincarnation"],
		L["No death camera when you can come back yourself, like with a soulstone."]), "check")
	GreyUnless(selfRes, IfOn)
	local exitButton = stack:Add(Check(content, "deathExitButton", L["Exit camera button"],
		L["Adds a button under the release popup to get your own view back."]), "check")
	GreyUnless(exitButton, IfOn)

	stack:Header(content, L["Rotation"])
	local right = stack:Add(Check(content, "deathOrbitRight", L["Turn clockwise"]), "check")
	GreyUnless(right, function(db) return IfOn(db) and not db.deathOrbitRandomDir end)
	local randomDir = stack:Add(Check(content, "deathOrbitRandomDir", L["Random direction"],
		L["Each death, the camera picks clockwise or counterclockwise at random."]), "check")
	randomDir:HookScript("OnClick", Refresh)
	GreyUnless(randomDir, IfOn)
	local speed = stack:Add(Slider(content, "deathOrbitSpeed", L["Turn speed"], 1, 20, 1, "%d°/sec"), "slider")
	GreyUnless(speed, IfOn)

	stack:Header(content, L["Zoom"])
	local zoom = stack:Add(Slider(content, "deathZoom", L["Zoom out by"], 0, 15, 0.5, L["%.1f yards"]), "slider")
	Tooltip(zoom, L["How far the camera pulls back while you're dead."])
	GreyUnless(zoom, IfOn)

	stack:Header(content, L["Height"])
	local level = stack:Add(Slider(content, "deathLevel", L["Raise the camera"], 0, 90, 5, "%d°"), "slider")
	Tooltip(level, L["How far the camera rises to look down on your body."])
	GreyUnless(level, IfOn)

	stack:Header(content, L["Screen"])
	-- Hide all except: the Mouseover page's groups, ticked (deathKeepGroups:
	-- ns.HoverGroupId -> true). (The release and resurrect popups always show.)
	local KEEP_TIP = L["The groups ticked here stay up while the death camera hides your frames."]
	-- (None until the settings load: the pages are built first.)
	local function KeepGroups()
		return ns.db and ns.GetHoverGroups() or {}
	end
	local function KeepTicked(group)
		local kept = ns.GetDB().deathKeepGroups
		return kept ~= nil and kept[ns.HoverGroupId(group)] and true or false
	end
	local function ToggleKeep(group)
		local db = ns.GetDB()
		db.deathKeepGroups = db.deathKeepGroups or {}
		local id = ns.HoverGroupId(group)
		db.deathKeepGroups[id] = not db.deathKeepGroups[id] or nil
	end
	RecordKey(content, "deathKeepGroups")
	local okKeep, keep = ns.MenuDropdown(content)
	if okKeep and keep and keep.SetupMenu then
		stack:Add(Label(content, "GameFontHighlight", L["Hide all except"]), "label")
		keep:SetWidth(260)
		keep.searchSkip = true -- (it shows the current ticks, not a label)
		keep:SetupMenu(function(_, root)
			for _, group in ipairs(KeepGroups()) do
				root:CreateCheckbox(group.name, function() return KeepTicked(group) end, function()
					ToggleKeep(group)
					return MenuResponse and MenuResponse.Refresh
				end)
			end
		end)
		if keep.SetSelectionText then
			keep:SetSelectionText(function()
				local ticked = {}
				for _, group in ipairs(KeepGroups()) do
					if KeepTicked(group) then ticked[#ticked + 1] = group.name end
				end
				return #ticked > 0 and table.concat(ticked, ", ") or L["None"]
			end)
		end
		keep.Refresh = function(self) self:GenerateMenu() end
		controls[#controls + 1] = keep
		stack:Add(keep, "dropdown")
		Tooltip(keep, KEEP_TIP)
		GreyUnless(keep, IfOn)
	end
	-- (The death screen, dim with dark edges: its own page now, Visions > Death Vision.)

	stack:Header(content, L["Music"])
	local songBox = ns.SkinEditBox(CreateFrame("EditBox", nil, content, "InputBoxTemplate"))
	songBox:SetSize(260, 20)
	songBox:SetAutoFocus(false)
	stack:Add(songBox, "box")
	RecordKey(content, "deathSongFiles")
	local function SaveSong(self) ns.GetDB().deathSongFiles = self:GetText() end
	songBox:SetScript("OnEnterPressed", function(self) SaveSong(self) self:ClearFocus() end)
	songBox:SetScript("OnEditFocusLost", SaveSong)
	songBox:SetScript("OnEscapePressed", function(self)
		self:SetText(ns.GetDB().deathSongFiles or "")
		self:ClearFocus()
	end)
	songBox.Refresh = function(self)
		local db = ns.GetDB()
		if not self:HasFocus() then self:SetText(db.deathSongFiles or "") end
		self:SetEnabled(IfOn() and ns.TriggerAnyRow("Death", "music"))
	end
	controls[#controls + 1] = songBox
	Tooltip(songBox, L["Music file IDs, separated by commas; one plays at random when you die."])
	stack:Note(content, L["Music file IDs, separated by commas. One is picked at random while the " ..
		"Die row's Music is ticked on the Scenes page."], 280)
end

-- Chat Cam (ChatCam.lua), started by NPCs talking; laid
-- out as the Quest Cam's below.
local function CreateChatCamPanel()
	local content, top, title = CameraSection(L["Chat Cam"], "Chat Cam")
	local subtitle = PageIntro(content, title, L["The camera turns toward NPCs as they talk near you."], top)
	-- (On or off: its two rows' cameras, on the Cameras page.)
	local function IfOn() return ns.TriggerAnyRow("Chat") or ns.TriggerAnyRow("ChatNearby") end

	local stack = Stack(subtitle, "label", true)
	stack:Header(content, L["Rotation"])
	local speed = stack:Add(Slider(content, "chatCamSwingSpeed", L["Swing speed"], 5, 40, 1, L["%d°/sec"]), "slider")
	Tooltip(speed, L["The fastest the camera swings toward a new speaker."])
	GreyUnless(speed, IfOn)
	local frame = stack:Add(Slider(content, "chatCamFrame", L["Leave the speaker off center"], 0, 20, 1, "%d°"), "slider")
	Tooltip(frame, L["How far from the screen's center the speaker ends up."])
	GreyUnless(frame, IfOn)
	local drift = stack:Add(Slider(content, "chatCamDrift", L["Drift"], 0, 10, 1, "%d°"), "slider")
	Tooltip(drift, L["How far the camera drifts side to side once settled."])
	GreyUnless(drift, IfOn)
	local search = stack:Add(Check(content, "chatCamSearch", L["Look around for speakers off screen"],
		L["The camera turns around to find speakers you can't see."]), "check")
	GreyUnless(search, IfOn)
	local immersive = stack:Add(Check(content, "chatCamImmersive", L["Ultra immersive"],
		L["Snaps to speakers, adds a tall letterbox with subtitles and fades the whole UI."], function(value)
			local db = ns.GetDB()
			db.chatCamImmersive = value
			-- (Its bars need the Letterbox page on. Off, as it starts: on for this alone, no bars anywhere else.)
			if value and not db.letterboxPage then db.letterboxPage, db.letterbox = true, false end
			ns.letterboxDirty = true
		end), "check")
	GreyUnless(immersive, IfOn)

	stack:Header(content, L["Zoom"])
	local distance = stack:Add(Slider(content, "chatCamDistance", L["Zoom in to about"], 1.5, 10, 0.5, L["%.1f yards"]), "slider")
	Tooltip(distance, L["The camera zooms in to this distance if you're farther out."])
	GreyUnless(distance, IfOn)
	local zoomSpeed = stack:Add(Slider(content, "chatCamZoomSpeed", L["Zoom in speed"], 0.25, 10, 0.25, L["%.2f yards/sec"]), "slider")
	Tooltip(zoomSpeed, L["The first swing waits for the zoom in to finish."])
	GreyUnless(zoomSpeed, IfOn)
	local zoomOutSpeed = stack:Add(Slider(content, "chatCamZoomOutSpeed", L["Zoom back out speed"], 0, 10, 0.25, L["%.2f yards/sec"]), "slider")
	Tooltip(zoomOutSpeed, L["How fast the camera zooms back out once the talking is over."])
	GreyUnless(zoomOutSpeed, IfOn)
	local zoomMax = stack:Add(Slider(content, "chatCamZoomMaxTime", L["Zoom takes at most"], 2, 30, 1, L["%d sec"]), "slider")
	Tooltip(zoomMax, L["The longest a zoom in or out can take."])
	GreyUnless(zoomMax, IfOn)

	stack:Header(content, L["Ending"])
	local quiet = stack:Add(Slider(content, "chatCamQuiet", L["Over after no one talks for"], 3, 30, 1, L["%d sec"]), "slider")
	Tooltip(quiet, L["How long no one must talk before the camera turns back."])
	GreyUnless(quiet, IfOn)
end

-- Not a CreateCameraModePanel page either (QuestCam.lua, started by the quest
-- giver event), but laid out the same way.
local QUEST_SIDES = {
	{ value = "click", text = L["Where you clicked them"] },
	{ value = "random", text = L["Either side, at random"] },
	{ value = "right", text = L["Your right"] },
	{ value = "left", text = L["Your left"] },
}
local function CreateQuestPanel()
	local content, top, title = CameraSection(L["Quest Cam"], "Quest Cam")
	local subtitle = PageIntro(content, title, L["When you talk to a quest giver, the camera zooms in and looks past you at them."], top)
	-- (On or off, and the wait before starting: its two rows', on the Cameras page.)
	local function IfOn() return ns.TriggerAnyRow("Quest") or ns.TriggerAnyRow("QuestGossip") end

	local stack = Stack(subtitle, "label", true)
	stack:Header(content, L["Starting"])
	local gossip = stack:Add(Check(content, "questCamAllGossip", L["Every NPC you talk to"],
		L["Also zooms in for NPCs with nothing to say about quests."]), "check")
	GreyUnless(gossip, function() return ns.TriggerAnyRow("Quest") end)
	local mounted = stack:Add(Check(content, "questCamNotMounted", L["Not while mounted"],
		L["Talking to a quest giver from your mount, the camera stays as it is."]), "check")
	GreyUnless(mounted, IfOn)
	local daily = stack:Add(Check(content, "questCamNotDaily", L["Not for dailies"],
		L["The camera stays put when a quest giver only has dailies or weeklies."]), "check")
	GreyUnless(daily, IfOn)

	stack:Header(content, L["Rotation"])
	local angle = stack:Add(Slider(content, "questCamAngle", L["Come round to the side"], 0, 90, 5, "%d°"), "slider")
	Tooltip(angle, L["How far the camera turns to one side to look past you."])
	GreyUnless(angle, IfOn)
	local turnTime = stack:Add(Slider(content, "questCamTurnTime", L["Turn to the side takes"], 1, 8, 0.5, L["%.1f sec"]), "slider")
	Tooltip(turnTime, L["How long the turn to the side takes."])
	GreyUnless(turnTime, IfOn)
	local SIDE_TIP = L["Which side of you the camera moves to."]
	local side = Dropdown(content, "questCamSide", QUEST_SIDES, 180)
	if side then
		side.inlineName = L["Side"]
		stack:Add(side, "dropdown")
		Tooltip(side, SIDE_TIP)
		GreyUnless(side, IfOn)
	else
		stack:Add(Label(content, "GameFontHighlight", L["Side"]), "label")
		for _, choice in ipairs(QUEST_SIDES) do
			local check = stack:Add(Choice(content, "questCamSide", choice.value, choice.text, SIDE_TIP), "check")
			GreyUnless(check, IfOn)
		end
	end
	local drift = stack:Add(Slider(content, "questCamDrift", L["Drift"], 0, 10, 1, "%d°"), "slider")
	Tooltip(drift, L["How far the camera drifts side to side once settled."])
	GreyUnless(drift, IfOn)

	stack:Header(content, L["Zoom"])
	local distance = stack:Add(Slider(content, "questCamDistance", L["Zoom in to about"], 1.5, 10, 0.5, L["%.1f yards"]), "slider")
	Tooltip(distance, L["The camera zooms in to this distance if you're farther out."])
	GreyUnless(distance, IfOn)
	local zoomSpeed = stack:Add(Slider(content, "questCamZoomSpeed", L["Zoom in speed"], 0.25, 10, 0.25, L["%.2f yards/sec"]), "slider")
	Tooltip(zoomSpeed, L["The camera turns to the side as it zooms in, then tilts down."])
	GreyUnless(zoomSpeed, IfOn)
	local zoomOutSpeed = stack:Add(Slider(content, "questCamZoomOutSpeed", L["Zoom back out speed"], 0, 10, 0.25, L["%.2f yards/sec"]), "slider")
	Tooltip(zoomOutSpeed, L["How fast the camera zooms back out once you walk away."])
	GreyUnless(zoomOutSpeed, IfOn)
	local zoomMax = stack:Add(Slider(content, "questCamZoomMaxTime", L["Zoom takes at most"], 2, 30, 1, L["%d sec"]), "slider")
	Tooltip(zoomMax, L["The longest a zoom in or out can take."])
	GreyUnless(zoomMax, IfOn)

	stack:Header(content, L["Height"])
	local lower = stack:Add(Slider(content, "questCamLower", L["Lower the camera"], 0, 45, 5, "%d°"), "slider")
	Tooltip(lower, L["How far the camera comes down toward eye level."])
	GreyUnless(lower, IfOn)
end

local function CreateTelePanel()
	local content, sectionTop, title = CameraSection(L["Tele Cam"], "Tele Cam")
	local subtitle = PageIntro(content, title, L["When you cast your Hearthstone or a teleport, the camera spins around you as it zooms in."], sectionTop)
	-- (On or off: the Hearthstone and teleport rows' cameras, on the Cameras page.)
	local function IfOn() return ns.TriggerAnyRow("Hearth") or ns.TriggerAnyRow("Teleport") end

	local stack = Stack(subtitle, "label", true)

	stack:Header(content, L["Rotation"])
	local accel = stack:Add(Slider(content, "teleSpinAccel", L["Then speeds up by"], 0, 30, 1,
		L["%d° per sec, each sec"]), "slider")
	Tooltip(accel, L["How fast the spin speeds up after the first half turn."])
	GreyUnless(accel, IfOn)
	local top = stack:Add(Slider(content, "teleSpinMax", L["Top speed"], 30, 360, 10, L["%d° per sec"]), "slider")
	Tooltip(top, L["The spin never goes faster than this."])
	GreyUnless(top, IfOn)
	local level = stack:Add(Slider(content, "teleLevel", L["Bring the camera down"], -30, 80, 5, "%d°"), "slider")
	Tooltip(level, L["As it turns, the camera also drops toward the ground. Negative values raise it instead."])
	GreyUnless(level, IfOn)

	stack:Header(content, L["Zoom"])
	local zoom = stack:Add(Check(content, "teleZoom", L["Zoom in over the cast"],
		L["The camera starts zooming in when the cast starts, and is still zooming in as you leave."]), "check")
	zoom:HookScript("OnClick", Refresh)
	GreyUnless(zoom, IfOn)
	local function IfZoom(db) return IfOn(db) and db.teleZoom end
	local close = stack:Add(Slider(content, "teleZoomClose", L["Zoom in to about"], 1.5, 20, 0.5, L["%.1f yards"]), "slider")
	Tooltip(close, L["The distance the zoom ends at as the cast finishes."])
	GreyUnless(close, IfZoom)
	local zoomBack = stack:Add(Slider(content, "teleZoomBackTime", L["If you cancel, zoom back out in"],
		0.5, 3, 0.25, L["%.2f sec"]), "slider")
	Tooltip(zoomBack, L["How fast the camera zooms back out to your own distance if you cancel the cast."])
	GreyUnless(zoomBack, IfZoom)

	stack:Header(content, L["Canceling"])
	local back = stack:Add(Check(content, "teleReturn", L["Turn back if you cancel"],
		L["If you cancel the cast, the camera turns back to where it was."]), "check")
	GreyUnless(back, IfOn)
end

-- The Camera Settings page, with a section for each camera.
function PageMakers.CreateCameraSettingsPanel()
	local canvas, content = CreateScrollPage(true) -- (each section has its own Reset)
	cameraSettingsContent = content
	local title = Label(content, "GameFontNormalLarge", L["Camera Settings"])
	title:SetPoint("TOPLEFT", 16, -16)
	local subtitle = PageIntro(content, title, L["Extra settings for cameras that aren't on the Scripts page yet."])
	cameraSettingsTop = subtitle
	subtitle.title = title
	-- (Greyed with the camera modes' switch, which is on the Cameras page.)
	RegisterPageSwitch(content, "cameraModes")

	-- (Everything below is made the first time the page is needed, not at
	-- login: lazyPages, 2026-12-03, Tools/lazy-pages-plan.md (2.5 MB on the
	-- stand-in). Its controls are the Scripts page's too (ns.SettingControl
	-- makes this page first). Not indented a step more, to keep the change small.)
	local function MakeBody()
	CreateFlightPanel()
	CreateStandingPanel()
	CreateCozyPanel()
	CreateTelePanel()
	CreateVistaPanel()
	CreateFishPanel()
	CreateWalkPanel()
	CreateAutoRunPanel()
	CreateDeathPanel()
	CreateQuestPanel()
	if ns.ChatCamCommand then -- (ChatCam.lua)
		CreateChatCamPanel()
	end
	-- Mouse Turn (MouseTurn.lua: dev copy only): a cap on right-click turning.
	if ns.mouseTurnState then
		local content, top, title = CameraSection(L["Mouse Turn"], "Mouse Turn")
		local subtitle = PageIntro(content, title, L["Keeps right-mouse turning smooth by capping and easing its speed."], top)
		local function IfOn(db) return db.mouseTurnCap end

		local stack = Stack(subtitle, "label", true)
		stack:Header(content, L["Cap"])
		local on = stack:Add(Check(content, "mouseTurnCap", L["Cap right-click turn speed"],
			L["Right-click turning never goes faster than the speed below."]),
			"check")
		on:HookScript("OnClick", Refresh)
		local speed = stack:Add(Slider(content, "mouseTurnCapSpeed", L["Top turn speed"], 30, 720, 10,
			L["%d° per sec"]), "slider")
		Tooltip(speed, L["The fastest you can turn."])
		GreyUnless(speed, IfOn)
		local ease = stack:Add(Slider(content, "mouseTurnCapEase", L["Ease back over"], 0.05, 1.5, 0.05,
			L["%.2f sec"]), "slider")
		Tooltip(ease, L["How long your own Mouse Look Speed takes to come back after you slow down."])
		GreyUnless(ease, IfOn)

		stack:Header(content, L["Ramp up"])
		local ramp = stack:Add(Check(content, "mouseTurnRamp", L["Ramp up right-click turn speed"],
			L["Each right-click turn starts slow and builds up to your own speed."]), "check")
		ramp:HookScript("OnClick", Refresh)
		local function IfRamp(db) return db.mouseTurnRamp end
		local rampStart = stack:Add(Slider(content, "mouseTurnRampStart", L["Start at"], 5, 100, 5,
			L["%d%% of your speed"]), "slider")
		Tooltip(rampStart, L["How fast a turn starts, as a share of your own Mouse Look Speed."])
		GreyUnless(rampStart, IfRamp)
		local rampTime = stack:Add(Slider(content, "mouseTurnRampTime", L["Up to full speed over"], 0.1, 2, 0.05,
			L["%.2f sec"]), "slider")
		Tooltip(rampTime, L["How long a turn takes to build up to full speed."])
		GreyUnless(rampTime, IfRamp)

		stack:Header(content, L["Both"])
		local pitch = stack:Add(Check(content, "mouseTurnCapPitch", L["Slow looking up and down too"],
			L["Looking up and down slows by the same share as turning."]), "check")
		GreyUnless(pitch, function(db) return db.mouseTurnCap or db.mouseTurnRamp end)
	end

	-- A folder tab for each camera (those with settings left: see
	-- LayoutCameraSections), the picked one's section on the panel under them.
	local tabList = {}
	for i, section in ipairs(cameraSections) do tabList[i] = { section.name } end
	local panel, buttons, Show, base, height = ns.FolderTabs(content, tabList, function(i)
		SectionState.Save(cameraTabPicked, cameraSections[i].key)
		RelayoutCameraSections()
	end) -- (one row: only the cameras with settings left show)
	panel:SetPoint("TOPLEFT", subtitle, "BOTTOMLEFT", -8, -(height + 16))
	panel:SetPoint("RIGHT", content, "RIGHT", -16, 0)
	base:SetPoint("TOPLEFT", panel, "TOPLEFT")
	local empty = Label(content, "GameFontHighlight", L["Every camera's settings are on the Scripts page now."])
	empty:SetPoint("TOPLEFT", subtitle, "BOTTOMLEFT", 0, -16)
	cameraSections.tabs = { panel = panel, buttons = buttons, Show = Show, empty = empty }
	-- (Each camera's tab a container over its section, 2026-11-17.)
	for i, section in ipairs(cameraSections) do
		ns.TabContainer(buttons[i], section.frame, "tabOn:Camera Settings:" .. tostring(section.key))
	end

	canvas:SetScript("OnShow", function()
		Refresh()
		RelayoutCameraSections()
	end)
	end
	-- (Without the camera scripts (ns.CameraSectionMoved) its hub icons are
	-- its sections: made now, as before.)
	if ns.CameraSectionMoved then
		ns.lazyControlSources[#ns.lazyControlSources + 1] = lazyPages.Add(canvas, "Camera Settings", MakeBody)
	else
		MakeBody()
	end
	canvas:Hide()
	-- In the Camera hub, an icon per camera, each showing just that camera.
	local ICONS = {
		-- (a gryphon for the Alliance, a bat otherwise)
		["Flight Cam"] = function()
			return UnitFactionGroup("player") == "Alliance" and "Interface\\Icons\\Ability_Mount_Gryphon_01"
				or "Interface\\Icons\\Ability_Hunter_Pet_Bat"
		end,
		["AFK Cam"] = "Interface\\Icons\\Spell_Nature_Sleep",
		["Cozy Cam"] = "Interface\\Icons\\Spell_Fire_Fire",
		["Tele Cam"] = "Interface\\Icons\\Spell_Arcane_TeleportStormWind",
		["Vista Cam"] = "Interface\\Icons\\Ability_Hunter_EagleEye",
		["Fish Cam"] = "Interface\\Icons\\Trade_Fishing",
		["RP Walk Cam"] = "Interface\\Icons\\INV_Boots_01",
		["Auto-run Cam"] = "Interface\\Icons\\Ability_Rogue_Sprint",
		["Death Cam"] = "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01",
		["Quest Cam"] = "Interface\\Icons\\INV_Misc_Book_08",
		["Chat Cam"] = "Interface\\Icons\\Ability_Warrior_BattleShout",
	}
	-- (and its group in the hub's row: at rest, travel, then moments)
	local GROUPS = {
		["AFK Cam"] = "At rest", ["Cozy Cam"] = "At rest", ["Vista Cam"] = "At rest", ["Fish Cam"] = "At rest",
		["Flight Cam"] = "Travel", ["Tele Cam"] = "Travel", ["Auto-run Cam"] = "Travel", ["RP Walk Cam"] = "Travel",
		["Quest Cam"] = "Moments", ["Chat Cam"] = "Moments",["Death Cam"] = "Moments",
	}
	local GROUP_ORDER = { ["At rest"] = 1, Travel = 2, Moments = 3 }
	-- (No icon per camera where there are scripts: each camera's settings
	-- are on its Scripts page; what's left here, settings no step uses, is
	-- on this page's one icon (dev copy only), a section for each camera.)
	if not ns.CameraSectionMoved then canvas.hubTabs = {} end
	for index, section in ipairs(canvas.hubTabs and cameraSections or {}) do
		local english = section.name
		for key in pairs(ICONS) do
			if section.name == L[key] then english = key end
		end
		canvas.hubTabs[#canvas.hubTabs + 1] = {
			name = english, icon = ICONS[english], resetContent = section.body,
			section = GROUPS[english], index = index,
			onSelect = function()
				cameraSections.focus = section
				canvas.scroll:SetVerticalScroll(0)
				RelayoutCameraSections()
			end,
			setSelect = function(select) section.selectTab = select end,
		}
	end
	table.sort(canvas.hubTabs or {}, function(a, b)
		local groupA, groupB = GROUP_ORDER[a.section] or 4, GROUP_ORDER[b.section] or 4
		if groupA ~= groupB then return groupA < groupB end
		return a.index < b.index
	end)
	-- (Dev copy only: every camera's settings are on its Scripts page, which
	-- makes its controls again from the ones here, so the page is still
	-- built for players, just not shown or searched.)
	if ns.isDev then RegisterSubpage(canvas, "Camera Settings") end
end

-- Blizzard's colour picker; the setup API changed in newer clients.
-- (The named palette's + opens it: OpenWheel.)
local function OpenWheel(r, g, b, onChange)
	local function apply()
		onChange(ColorPickerFrame:GetColorRGB())
	end
	local function cancel(previous)
		onChange(previous.r or previous[1], previous.g or previous[2], previous.b or previous[3])
	end
	if ColorPickerFrame.SetupColorPickerAndShow then
		ColorPickerFrame:SetupColorPickerAndShow({
			r = r, g = g, b = b, hasOpacity = false, swatchFunc = apply, cancelFunc = cancel,
		})
	else
		ColorPickerFrame.hasOpacity = false
		ColorPickerFrame.previousValues = { r, g, b }
		ColorPickerFrame.func = apply
		ColorPickerFrame.cancelFunc = cancel
		ColorPickerFrame:SetColorRGB(r, g, b)
		ColorPickerFrame:Show()
	end
end
-- A single swatch's color: the named palette popped up at the cursor
-- (ColorPalette.lua), whose + opens the wheel. Also used by the
-- minimap button's menu (ns.OpenColorPicker). (2026-11-19: was the wheel.)
local function OpenColorPicker(r, g, b, onChange)
	if ns.ColorPalette and ns.ColorPalette.Pop then return ns.ColorPalette.Pop(r, g, b, onChange, OpenWheel) end
	OpenWheel(r, g, b, onChange)
end
ns.OpenColorPicker = OpenColorPicker
ns.OpenWheel = OpenWheel

-- Sub-page: the visual effects' General tab (the Atmosphere hub's first):
-- the master switch, the Turn off in grid, the letterbox, vignette, inns,
-- weather and depth of field.
-- The master switch, on both tabs: off, none of the effects show (each keeps
-- its own setting), and the tab's other controls grey out.
local function VisualEffectsSwitch(content, anchor)
	local master = Check(content, "visualEffects", L["Enable Visual Effects"],
		L["Turns the whole Atmosphere hub on or off at once."], function(value)
			ns.GetDB().visualEffects = value
			ns.letterboxDirty = true
			if ns.RefreshTint then ns.RefreshTint() end
			if ns.ApplyGraphicsPlus then ns.ApplyGraphicsPlus() end
			Refresh()
		end)
	master:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", -2, -14)
	RegisterPageSwitch(content, "visualEffects", master)
	return master
end

function PageMakers.CreateEffectsPanel()
	local canvas, content = CreateScrollPage()

	local title = Label(content, "GameFontNormalLarge", L["Visual Effects"])
	title:SetPoint("TOPLEFT", 16, -16)
	-- Load Atmosphere (2026-11-22, Modules.lua): its top line's Load button
	-- (ns.LoadPartButton); left out, from the next reload none of Atmosphere's
	-- code runs (the tint, letterbox, edge haze, Graphics+ and Cinematic's
	-- music). Left out: this page has only that, and the hub's other pages
	-- aren't made.
	ns.LoadPartButton(content, "atmosphere")
	if not ns.ModuleLoaded("atmosphere") then
		PageIntro(content, title,
			L["Atmosphere isn't loaded: no tint, letterbox, haze, Graphics Boost or music runs, and their pages are gone."])
		canvas:SetScript("OnShow", PageShown(Refresh, content))
		canvas:Hide()
		RegisterSubpage(canvas, "Effects", L["Visual Effects"])
		return
	end

	local subtitle = PageIntro(content, title,
		L["How the world looks and sounds in CineMode. Each card below opens its page."])

	content.areaChoice = "Effects" -- (before its switch is made: MakeHeaderSwitch)
	local master = VisualEffectsSwitch(content, subtitle)

	-- (Everything below is made the first time the page is needed, not at
	-- login: lazyPages, 2026-12-03, Tools/lazy-pages-plan.md. Not indented a
	-- step more, to keep the change small.)
	local function MakeBody()
	-- The hub's other pages as cards under the switch (2026-12-06: ns.HubCards).
	-- (Each with its Off, CineMode or Always: ns.AreaList, 2026-12-26.)
	local cards = ns.AreaList(ns.lowHealthKit, content, "Atmosphere", "Effects")
	if cards then
		-- (Where the other areas' lists are, 2026-12-26: no jump from one area to the next.)
		cards:SetPoint("TOPLEFT", master, "BOTTOMLEFT", -2, 1)
	end
	-- (The vignette's, glow's and haze's rows and strengths: the Screen
	-- Effects icon's page since 2026-12-06, below. Under the cards they
	-- looked left over, the user.)
	canvas:SetScript("OnShow", PageShown(function()
		Refresh()
		if cards then cards.Refresh() end
	end, content))
	end
	ns.lazyControlSources[#ns.lazyControlSources + 1] = lazyPages.Add(canvas, "Effects", MakeBody)
	canvas:Hide()
	-- (Its own name, not "General": Quality of life has a General page. Shown as
	-- Visual Effects in search, and General on its icon.)
	RegisterSubpage(canvas, "Effects", L["Visual Effects"])
end

-- (The Tint tab's Style page: TintStyle.lua. Letterbox, Weather, Screen Effects, Graphics Boost and Audio:
-- Atmosphere/VisualsPages.lua, 2026-12-26.)

-- The frames tables (Standard Frames, Gamepad, Advanced Frames): the
-- name, then a column per situation ({ heading, isOn, list, needs "stay
-- cinematic in combat", tip }): Always, the fights and targets, then the
-- places (ns.PLACE_SHOW). Narrow columns, so all eight fit beside the
-- scrollbar: a heading of two words or more takes two lines, the last lines level.
-- With the dropdowns (ns.GRID_MENUS) the name has the old Roles column's room
-- too: longer names in full, and the section tabs in one row.
local FRAME_LABEL_WIDTH, FRAME_COLUMN_WIDTH, FRAME_HEADING_HEIGHT = ns.GRID_MENUS and 212 or 160, 52, 24
local FRAME_COLUMNS = {
	{ L["Always"], ns.IsCineShowOn, "cineShow", false },
	{ L["In combat"], ns.IsCombatShowOn, "combatShow", true },
	{ L["Tar enemy"], ns.IsEnemyShowOn, "enemyShow", false },
	{ L["Tar friendly"], ns.IsFriendlyShowOn, "friendlyShow", false },
}
for _, place in ipairs(ns.PLACE_SHOW) do
	FRAME_COLUMNS[#FRAME_COLUMNS + 1] = {
		place.label, function(key) return ns.IsPlaceShowOn(place.list, key) end, place.list, false, place.tip,
	}
end

ns.FRAME_COLUMNS = FRAME_COLUMNS -- (a Show in row's columns, for the pages outside this file)

local function FrameHeading(parent, text)
	local heading = Label(parent, "GameFontNormalSmall", (text:gsub("^(.*) ", "%1\n")))
	heading:SetSize(FRAME_COLUMN_WIDTH, FRAME_HEADING_HEIGHT)
	heading:SetJustifyH("CENTER")
	heading:SetJustifyV("BOTTOM")
	return heading
end

-- A row whose frame can be turned off altogether (item.showKey, a setting
-- on unless false): a box before its name, the name moved over for it.
-- Unticked, the row's other controls grey (RowShown).
local SHOW_BOX_ROOM = 20
-- (item.usable(): false greys the row too, with no box: Exit CineMode's
-- row while its boxes are used instead.)
local function RowShown(item)
	if item.usable and not item.usable() then return false end
	return not item.showKey or ns.GetDB()[item.showKey] ~= false
end
local function ShowBox(content, item, rowLabel)
	if not item.showKey then return end
	local box = Check(content, item.showKey, "", item.showTip, function(value)
		ns.GetDB()[item.showKey] = value
		if item.showChanged then item.showChanged() end
		Refresh()
	end)
	box:SetSize(22, 22)
	box.Refresh = function(self) self:SetChecked(RowShown(item)) end
	local point, relativeTo, relativePoint, x, y = rowLabel:GetPoint(1)
	rowLabel:SetPoint(point, relativeTo, relativePoint, x + SHOW_BOX_ROOM, y)
	rowLabel:SetWidth(rowLabel:GetWidth() - SHOW_BOX_ROOM)
	box:SetPoint("RIGHT", rowLabel, "LEFT", 0, 0)
end

-- The page helpers the dropdown grids share (GridRows.lua's ns.GridRow).
ns.GRID_KIT = { controls = controls, Label = Label, Tooltip = Tooltip,
	FrameHeading = FrameHeading, RecordKey = RecordKey, RecordRow = RecordRow,
	Refresh = Refresh, headingHeight = FRAME_HEADING_HEIGHT, ShowBox = ShowBox, RowShown = RowShown,
	Dropdown = Dropdown, PageSwitch = PageSwitch } -- (Dropdown, PageSwitch: FrameLinks.lua's Addon Frame Links)

-- Sub-page: the cameras (CameraRows.lua). A row per trigger (an emote, a
-- campfire, going AFK, a flight, dying...) and the camera it starts, as the
-- Nameplates page's Marks grid: a line with chips for what's set apart from
-- the usual, its settings in a drawer under it (its name, its camera with
-- Music and CineMode, When it may start, and what its trigger needs: buffs,
-- seat words, a wait). A copy gives a trigger a second camera somewhere
-- else: a trigger's rows are tried top to bottom, the first whose When fits
-- picks the camera.
function PageMakers.CreateCamerasPanel()
	local canvas, content = CreateScrollPage()

	local title = Label(content, "GameFontNormalLarge", L["General"]) -- (the Camera hub's first page)
	title:SetPoint("TOPLEFT", 16, -16)
	-- Load Cameras (2026-11-21, Modules.lua): its top line's Load button
	-- (ns.LoadPartButton); left out, from the next reload no camera's code
	-- runs at all (Camera/: the cameras, scenes, triggers, scripts, shots,
	-- Shoulder and Skyriding Cam). Left out: this page has only that, and the
	-- hub's other pages aren't made.
	ns.LoadPartButton(content, "cameras")
	if not ns.ModuleLoaded("cameras") then
		PageIntro(content, title, L["Cameras aren't loaded: none of them run, and their pages are gone."])
		canvas:SetScript("OnShow", PageShown(Refresh, content))
		canvas:Hide()
		RegisterSubpage(canvas, "Cameras")
		return
	end
	local subtitle = PageIntro(content, title,
		L["In CineMode, the camera moves on its own when things happen, like emotes, flights or going AFK."] .. "\n\n" ..
		L["In the camera modes, the minimap and objective tracker hover times and the buff and chat pop-up " ..
		"times use their short defaults, so the view clears quickly."])
	content.areaChoice = "Cameras" -- (before its switch is made: MakeHeaderSwitch)
	CameraModesSwitch(content, subtitle)
	-- (Its four lines: Shoulder Cam (Skyriding Cam over it, retail), Auto Cams, Quick Cams and Controls, 2026-12-26;
	-- every camera's own switch is on Auto Cams, the Controls' on theirs. Made the first time the page is needed.)
	do
		local cameraContent = content -- (the Scenes page's below)
		lazyPages.Add(canvas, "Cameras", function()
			local cards = ns.AreaList(ns.lowHealthKit, cameraContent, "Camera", "Cameras")
			if cards then cards:SetPoint("TOPLEFT", subtitle, "BOTTOMLEFT", -4, -14) end
			FitContentHeight(cameraContent)
		end)
		canvas:SetScript("OnShow", PageShown(Refresh, cameraContent))
	end
	canvas:Hide()
	RegisterSubpage(canvas, "Cameras")

	-- The Scenes page: the rows, a page of their own (the Camera hub's second).
	canvas, content = CreateScrollPage()
	local header = Label(content, "GameFontNormalLarge", L["Scenes"])
	header:SetPoint("TOPLEFT", 16, -16)
	local help = PageIntro(content, header,
		L["Each row is a scene that plays its camera when one of its triggers happens."])
	-- (Its own switch, under Enable Cameras: off, no scene plays from a
	-- trigger, CameraRows.lua's ns.TriggerRowNow.)
	local switch = PageSwitch(content, "cameraScenes", L["Enable Page"],
		L["Lets the scenes below play their cameras when their triggers happen."], help, function()
			if ns.CameraRowsChanged then ns.CameraRowsChanged() end
		end)

	-- Each trigger's name and tip (the events' from ns.EVENTS and EVENT_TIPS).
	local LABELS = { Walk = L["Auto-walk (RP walk)"], Run = L["Auto-run"], Death = L["Die"],
		Chat = L["NPCs you talk to"], ChatNearby = L["NPCs chatting nearby"] }
	for _, event in ipairs(ns.EVENTS) do LABELS[event.key] = event.label end
	-- (A trigger of your own: what starts it, "/cheer"; its name is the row's.)
	local function TriggerName(trigger)
		return trigger.custom and ns.DescribeTriggerSource(ns.SceneTriggers(trigger.key)[1]) or trigger.key
	end
	-- (A group's lead: the scene's name, CameraRows.lua's SCENE_GROUPS.)
	local function SceneName(trigger)
		local group = ns.SceneGroupOf(trigger.key)
		return group and group.name or LABELS[trigger.key] or TriggerName(trigger)
	end
	local function RowLabel(id)
		local trigger, copy = ns.CameraRowTrigger(id)
		return SceneName(trigger) .. (copy and " (" .. copy .. ")" or "")
	end
	-- (A built-in scene's own triggers' names: a group's members'.)
	-- A built-in scene's own triggers: a list of { key, name } (a line each on
	-- its page), or their names joined (less those taken off it).
	local function BuiltInList(key)
		local list = {}
		for _, member in ipairs(ns.SceneGroupMembers(key)) do
			list[#list + 1] = { key = member, name = LABELS[member] or member }
		end
		return list
	end
	local function BuiltInNames(key)
		local names = {}
		for _, each in ipairs(BuiltInList(key)) do
			if not ns.TriggerDropped(each.key) then names[#names + 1] = each.name end
		end
		return table.concat(names, ", ")
	end
	-- For the General page's camera tabs (CameraManager.lua): a row's name and
	-- triggers (here, with the page not made yet), and the row shown on this
	-- page (made first), its settings open, scrolled to and lit.
	ns.SceneRowLabel = RowLabel
	function ns.SceneRowTriggers(id)
		local trigger, copy = ns.CameraRowTrigger(id)
		if copy or trigger.custom then return TriggerName(trigger) end
		return BuiltInNames(trigger.key)
	end
	local ShowSceneRow, MakeScenes -- (the body's, and its maker)
	function ns.ShowSceneRow(id)
		if not MakeScenes("a camera's scene picked") then return end -- (its build stopped partway)
		ShowSceneRow(id)
	end

	-- (Everything below is made the first time the page is needed, not at
	-- login: lazyPages, 2026-12-03, Tools/lazy-pages-plan.md. Not indented a
	-- step more, to keep the change small.)
	local function MakeBody()
	local TIPS = {
		Walk = L["Auto-running in walk mode."],
		Run = L["Auto-running."],
		Death = L["Dying, until you release or are resurrected."],
		Chat = L["An NPC talking to you or your party; the camera swings toward whoever's talking."],
		ChatNearby = L["Other NPCs talking near you, once you've stood still a while."],
	}
	local MUSIC_TIP = L["Starts music as this camera starts; needs the Audio page on."]
	local MUSIC_TIPS = {
		AFK = MUSIC_TIP,
		Still = MUSIC_TIP .. L[" Off also keeps music from coming back after a pause while you stand still."],
		Death = L["Plays a song of its own while the death camera runs."],
	}
	local CINE_TIP = L["Brings CineMode on while this camera runs, when Start in CineMode is off."]
	-- What each trigger needs besides (its own row's drawer only: the copies share it).
	local EXTRAS = {
		Campfire = { L["Buffs"], list = "cozyBuffs", tip = L["Buff names or spell IDs, separated by commas."] },
		Chair = { L["Seats"], list = "cozyChairWords", tip = L["Words in an object's name that mark it as a seat, separated by commas."] },
		Still = { L["Wait"], slider = { "idleOrbitDelay", L["After standing still for"], 5, 300, 5, L["%d sec"] },
			tip = L["How long you stand still before this row's camera starts."] },
		Quest = { L["Wait"], slider = { "questCamDelay", L["Wait before starting"], 0, 10, 0.5, L["%.1f sec"] },
			tip = L["How long the camera waits on a quest window before it starts."] },
		QuestGossip = { L["Wait"], slider = { "questCamGossipDelay", L["Wait before starting"], 0, 10, 0.5,
			L["%.1f sec"] }, tip = L["How long the camera waits on the window before it starts."] },
		Walk = { L["Wait"], slider = { "walkCameraDelay", L["After auto-walking for"], 0, 60, 1, L["%d sec"] } },
		Run = { L["Wait"], slider = { "runCameraDelay", L["After auto-running for"], 0, 60, 1, L["%d sec"] } },
		ChatNearby = { L["Wait"], slider = { "chatNearbyDelay", L["After standing still for"], 0, 60, 1,
			L["%d sec"] }, tip = L["How long you stand still before NPCs chatting nearby start this camera."] },
	}
	-- (Fade at once, beside CineMode on these rows: the trigger's own row's.)
	local INSTANT = { Flight = "taxiInstant", Walk = "walkInstant", Run = "runInstant" }
	local GO_TIP = L["How long you keep going before this row's camera starts."]
	-- (Short camera names, for the chips; their colors: back, then text.)
	local SHORT = { cozy = L["Cozy"], vista = L["Vista"], fish = L["Fish"], afk = L["AFK"], tele = L["Tele"],
		flight = L["Flight"], quest = L["Quest"], walk = L["RP Walk"], run = L["Auto-run"], [true] = L["Death"],
		chat = L["Chat"], death = L["Death"] }
	local CAM_CHIP = {
		cozy = { 0.29, 0.19, 0.03, 1, 0.77, 0.42 }, tele = { 0.18, 0.12, 0.29, 0.78, 0.66, 1 },
		afk = { 0.13, 0.19, 0.29, 0.66, 0.77, 1 }, vista = { 0.05, 0.23, 0.21, 0.5, 0.88, 0.83 },
		fish = { 0.05, 0.16, 0.27, 0.5, 0.75, 1 }, flight = { 0.09, 0.23, 0.29, 0.62, 0.88, 1 },
		quest = { 0.29, 0.24, 0.03, 1, 0.88, 0.4 }, walk = { 0.09, 0.23, 0.09, 0.62, 0.89, 0.62 },
		run = { 0.09, 0.23, 0.09, 0.62, 0.89, 0.62 }, [true] = { 0, 0, 0, 0.85, 0.85, 0.85 },
		death = { 0, 0, 0, 0.85, 0.85, 0.85 },
		chat = { 0.27, 0.09, 0.2, 1, 0.66, 0.85 } }
	local WHEN_CHIP = { 0.08, 0.2, 0.35, 0.55, 0.8, 1 }
	local NEVER_CHIP = { 0.35, 0.25, 0.05, 1, 0.8, 0.35 }
	local PLAIN_CHIP = { 0.18, 0.18, 0.18, 0.8, 0.8, 0.8 }
	local MINE_CHIP = { 0.18, 0.29, 0.11, 0.73, 0.89, 0.54 }
	local PLACE_NAMES = { world = L["Open world"], city = L["Cities"], instance = L["Instances"],
		bg = L["BGs & arenas"], group = L["Grouped"] }
	local PLACE_WORDS = { "world", "city", "instance", "bg" }
	local WHEN_LAYOUT = { groups = { ns.GRID_COMBAT, ns.GRID_LOCATION }, edit = true }
	local WHEN_HELP = { [ns.GRID_COMBAT] = L["Whether this row's camera may start in or after a fight."],
		[ns.GRID_LOCATION] = L["Where this row's camera may start."] }

	-- A row's line: its arrows, on/off tick, name and chips, then copy, open and remove;
	-- its drawer under it, a line each (Name, Camera, When, and what its
	-- trigger needs).
	local ROW_W, ROW_H, ON_X, NAME_X, NAME_W, CHIPS_X, CHIPS_W = 590, 28, 16, 46, 206, 256, 252
	local DRAWER_X, LINE_H, LABEL_W = 20, 34, 62
	-- Copies of a row (its copy button; false hides it again). Copies made
	-- show either way, with their arrows and remove button.
	local SHOW_COPY = true

	-- (The line above the rows: New trigger, Import and Sort by. The New
	-- trigger panel opens under it, the rows below that.)
	local bar = CreateFrame("Frame", nil, content)
	bar:SetSize(ROW_W, 26)
	do
		local windows = Check(content, "pauseCamsInWindows", L["Pause cameras while a window is open"],
			L["Scenes pause while a window like the map or spellbook is open."])
		windows:SetPoint("TOPLEFT", switch, "BOTTOMLEFT", 2, -2)
		bar:SetPoint("TOPLEFT", windows, "BOTTOMLEFT", 0, -2)
	end
	local grid = CreateFrame("Frame", nil, content)
	grid:SetSize(ROW_W, ROW_H)
	grid:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -2)
	local rows, drawers, opened = {}, {}, {}
	local MakeRow -- (below)
	local function Changed()
		ns.SyncAllSceneGroups() -- (a group's members follow its row)
		ns.CameraRowsChanged()
		Refresh()
	end
	local function WhenChanged()
		ns.SyncAllSceneGroups()
		ns.CameraRowsChanged()
	end
	local function Toggle(id)
		opened[id] = not opened[id]
		grid:Refresh()
	end
	local function OwnName(id)
		local db = ns.GetDB()
		local own = db and db.cameraRows and db.cameraRows[id .. ".name"]
		return type(own) == "string" and own or ""
	end
	local function HasCamera(id)
		local trigger = ns.CameraRowTrigger(id)
		return ns.CameraRowValue(id, "camera") ~= trigger.off
	end
	-- (The rows a row's When may follow, by their keys: every row shown, your
	-- name for it first.)
	local function FollowChoices()
		local list = {}
		for _, id in ipairs(ns.CameraRowOrder()) do
			list[#list + 1] = { ns.CameraRowKey(id), OwnName(id) ~= "" and OwnName(id) or RowLabel(id) }
		end
		return list
	end
	local function FollowLabel(key)
		local id = tostring(key):match("^trig:(.+)$")
		if id and ns.CameraRowTrigger(id) then return OwnName(id) ~= "" and OwnName(id) or RowLabel(id) end
		return tostring(key)
	end

	-- What's set apart from the usual on a row, for its chips: { text, color }.
	local function RowChips(id, parts)
		local trigger, copy = ns.CameraRowTrigger(id)
		local db, key = ns.GetDB(), ns.CameraRowKey(id)
		local camera = ns.CameraRowValue(id, "camera")
		if camera == trigger.off then return { { L["No camera"], PLAIN_CHIP } } end
		-- (A shot: its name, in its camera's colors; a trigger of your own: Mine first.)
		local base = ns.ShotBase(camera)
		local list = { { base ~= camera and ns.CameraName(camera) or SHORT[camera] or ns.CameraName(camera) or tostring(camera),
			CAM_CHIP[base] or PLAIN_CHIP } }
		if trigger.custom then table.insert(list, 1, { L["Mine"], MINE_CHIP }) end
		-- (More than one trigger: how many, its own one counted for a built-in scene.)
		if not copy and ns.SceneTakesTriggers(trigger.key) then
			local count = #ns.SceneTriggers(trigger.key) + (trigger.custom and 0 or 1)
			if count > 1 then list[#list + 1] = { (L["%d triggers"]):format(count), PLAIN_CHIP } end
		end
		if trigger.music and ns.CameraRowValue(id, "music") then list[#list + 1] = { L["Music"], PLAIN_CHIP } end
		if trigger.cine and ns.CameraRowValue(id, "cine") then list[#list + 1] = { "CineMode", PLAIN_CHIP } end
		for _, member in ipairs(copy and { trigger.key } or ns.SceneGroupMembers(trigger.key)) do
			local extra = EXTRAS[member]
			local delay = extra and extra.slider and db[extra.slider[1]]
			if delay and delay > 0 and member ~= "Still" then
				list[#list + 1] = { (L["Wait %s sec"]):format(delay), PLAIN_CHIP }
			end
			if not copy and member == "Still" then
				list[#list + 1] = { (L["%d sec"]):format(db.idleOrbitDelay or 0), PLAIN_CHIP }
			end
		end
		-- (Following a row: just that, its When being that row's.)
		local leader = db.rowFollow and db.rowFollow[key]
		if leader then
			list[#list + 1] = { (L["Follows %s"]):format(FollowLabel(leader)), WHEN_CHIP }
			return list
		end
		if trigger.key ~= "Death" and not ns.CameraRowAlways(id) and ns.IsCombatShowOn(key) then
			list[#list + 1] = { L["In combat"], WHEN_CHIP }
		end
		if ns.CameraRowCalm(id) then list[#list + 1] = { L["Calm Timer"], WHEN_CHIP } end
		local rule = db.frameRules and db.frameRules[key]
		if type(rule) == "string" and rule:find("%S") then
			list[#list + 1] = { rule, WHEN_CHIP }
		elseif not ns.CameraRowAlways(id) and parts then
			local ticked, missing, all = {}, {}, 0
			for _, word in ipairs(parts.words()) do ticked[word] = true end
			for _, word in ipairs(PLACE_WORDS) do
				if parts.grid[word] then
					all = all + 1
					if not ticked[word] then missing[#missing + 1] = PLACE_NAMES[word] end
				end
			end
			if #missing == 0 then
				-- (Everywhere: nothing set apart.)
			elseif #missing == 1 and #missing < all then
				list[#list + 1] = { (L["Not in %s"]):format(missing[1]), WHEN_CHIP }
			else
				local names = {}
				for _, word in ipairs({ "world", "city", "instance", "bg", "group" }) do
					if ticked[word] then names[#names + 1] = PLACE_NAMES[word] end
				end
				list[#list + 1] = #names == 0 and { L["Never"], NEVER_CHIP } or { table.concat(names, ", "), WHEN_CHIP }
			end
		end
		return list
	end

	-- A camera choice for a row: a dropdown, or on a client without the
	-- modern one a button that steps through them.
	local function CameraPick(parent, id)
		local trigger = ns.CameraRowTrigger(id)
		local function Set(value)
			ns.SetCameraRowValue(id, "camera", value)
			Changed()
		end
		-- Its cameras, and My Shots' shots where it has the cozy camera (the
		-- standing-still ones a shot is made from), No camera last
		-- (CameraTriggerEditor.lua).
		local function Cameras() return ns.CameraChoiceValues(trigger.cameras) end
		local takesShots = false
		for _, value in ipairs(trigger.cameras) do takesShots = takesShots or value == "cozy" end
		local ok, pick = ns.MenuDropdown(parent)
		if ok and pick and pick.SetupMenu then
			pick:SetWidth(150)
			pick:SetupMenu(function(_, root)
				for _, value in ipairs(Cameras()) do
					root:CreateRadio(ns.CameraName(value) or tostring(value), function()
						return ns.GetDB() ~= nil and ns.CameraRowValue(id, "camera") == value
					end, function() Set(value) end)
				end
				-- (New shot...: made, picked, and My Shots opened on it.)
				if takesShots and not ns.SHOTS_RETIRED and #(ns.ShotList()) < ns.SHOT_MAX then
					root:CreateButton(L["New shot..."], function() ns.NewShotFor(Set) end)
				end
			end)
			pick.Refresh = function(self) self:GenerateMenu() end
		else
			pick = ns.PanelButton(parent)
			pick:SetSize(150, 22)
			pick:SetScript("OnClick", function()
				local now, list = ns.CameraRowValue(id, "camera"), Cameras()
				for i, value in ipairs(list) do
					if value == now then
						Set(list[i % #list + 1])
						return
					end
				end
				Set(list[1])
			end)
			pick.Refresh = function(self) self:SetText(ns.CameraName(ns.CameraRowValue(id, "camera")) or "") end
		end
		pick.searchSkip = true
		controls[#controls + 1] = pick
		return pick
	end

	local function MoveButton(row, id, by)
		local button = CreateFrame("Button", nil, row)
		button:SetSize(14, 14)
		button:SetPoint("LEFT", row, "LEFT", 2, by < 0 and 7 or -7)
		local art = by < 0 and "Interface\\Buttons\\Arrow-Up-" or "Interface\\Buttons\\Arrow-Down-"
		button:SetNormalTexture(art .. "Up")
		button:SetPushedTexture(art .. "Down")
		button:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
		Tooltip(button, by < 0 and L["Move this row up so its trigger tries it sooner."]
			or L["Move this row down so its trigger tries it later."])
		button:SetScript("OnClick", function()
			ns.MoveCameraRow(id, by)
			Changed()
		end)
		return button
	end

	-- The rows as shown, grouped by their first row's camera's name (Sort
	-- by: Camera, the default; an older saved "camera" too) then by scene
	-- name, or by scene name alone (Scene); no camera last. Each scene's
	-- rows together in their order.
	local HUB_NAMES = { cozy = "Cozy Cam", vista = "Vista Cam", fish = "Fish Cam", afk = "AFK Cam",
		tele = "Tele Cam", flight = "Flight Cam", quest = "Quest Cam", walk = "RP Walk Cam", run = "Auto-run Cam",
		[true] = "Death Cam", chat = "Chat Cam", death = "Death Cam" }
	local SORTS = { { nil, "Camera" }, { "trigger", "Scene" } }
	local function SortOf()
		return ns.GetDB().cameraRows.sort == "trigger" and "trigger" or nil
	end
	local function ShownRows()
		local sort = SortOf()
		local groups, byTrigger = {}, {}
		for _, id in ipairs(ns.CameraRowOrder()) do
			local trigger = ns.CameraRowTrigger(id)
			local group = byTrigger[trigger]
			-- (The Die row with its own camera: Death Vision's page has all of it.)
			local elsewhere = ns.VisionOwnsScene(id)
			if not group and not elsewhere then
				-- (Its name without a leading slash: /dance among the d's.)
				local name = SceneName(trigger):gsub("^%p+", ""):lower()
				local camera, cam = ns.ShotBase(ns.CameraRowValue(id, "camera")), ""
				if sort == nil then
					cam = HUB_NAMES[camera] and (ns.CAMERA_NAMES[camera] or ""):lower() or "\255"
				end
				group = { name = name, cam = cam }
				byTrigger[trigger], groups[#groups + 1] = group, group
			end
			if not elsewhere then group[#group + 1] = id end
		end
		table.sort(groups, function(a, b)
			if a.cam ~= b.cam then return a.cam < b.cam end
			return a.name < b.name
		end)
		local sorted = {}
		for _, group in ipairs(groups) do
			for _, id in ipairs(group) do sorted[#sorted + 1] = id end
		end
		return sorted
	end
	local function SetSort(value)
		ns.GetDB().cameraRows.sort = value
		Refresh()
	end
	-- (a dropdown, or on a client without the modern one a button that steps)
	local ok, sort = ns.MenuDropdown(content)
	if ok and sort and sort.SetupMenu then
		sort:SetWidth(110)
		sort:SetupMenu(function(_, root)
			for _, entry in ipairs(SORTS) do
				root:CreateRadio(L[entry[2]], function() return ns.GetDB() ~= nil and SortOf() == entry[1] end,
					function() SetSort(entry[1]) end)
			end
		end)
		sort.Refresh = function(self) self:GenerateMenu() end
	else
		sort = ns.PanelButton(content)
		sort:SetSize(110, 22)
		sort:SetScript("OnClick", function()
			local now = SortOf()
			for i, entry in ipairs(SORTS) do
				if entry[1] == now then SetSort(SORTS[i % #SORTS + 1][1]) return end
			end
		end)
		sort.Refresh = function(self)
			local now = SortOf()
			for _, entry in ipairs(SORTS) do
				if entry[1] == now then self:SetText(L[entry[2]]) end
			end
		end
	end
	sort:SetPoint("RIGHT", bar, "RIGHT", 0, 0)
	sort.searchSkip = true
	Tooltip(sort, L["Lists the rows by camera name or by scene name."])
	controls[#controls + 1] = sort
	local sortLabel = content:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	sortLabel:SetPoint("RIGHT", sort, "LEFT", -6, 0)
	sortLabel:SetText(L["Sort by"])
	-- A trigger of your own (CustomTriggers.lua): a new one, made in the New
	-- trigger panel (CameraTriggerEditor.lua) and added to the rows on Save,
	-- or one a friend shared.
	do
		local draft
		draft = ns.BuildTriggerDraft(content, { width = ROW_W, Tooltip = Tooltip,
			onSaved = function() Changed() end,
			onShown = function(shown)
				grid:ClearAllPoints()
				if shown then
					grid:SetPoint("TOPLEFT", draft, "BOTTOMLEFT", 0, -8)
				else
					grid:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -2)
				end
				FitContentHeight(content)
			end })
		draft:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -2)
		local newTrigger = ns.PanelButton(content)
		newTrigger:SetSize(110, 22)
		newTrigger:SetPoint("LEFT", bar, "LEFT", 0, 0)
		newTrigger:SetText(L["+ New scene"])
		newTrigger.searchLabel = L["+ New scene"]
		Tooltip(newTrigger, L["Make a scene of your own with its triggers, camera and end."])
		newTrigger:SetScript("OnClick", function() draft:Open() end)
		newTrigger.Refresh = function(self)
			local count = 0
			for _ in tostring(ns.GetDB().cameraRows.custom or ""):gmatch("[^,]+") do count = count + 1 end
			self:SetEnabled(count < ns.CUSTOM_TRIGGER_MAX)
		end
		controls[#controls + 1] = newTrigger
		local import = ns.PanelButton(content)
		import:SetSize(70, 22)
		import:SetPoint("LEFT", newTrigger, "RIGHT", 6, 0)
		import:SetText(L["Import"])
		import.searchSkip = true
		Tooltip(import, L["Add a scene or shot a friend shared (the text from their Share button)."])
		import:SetScript("OnClick", function()
			ns.ShowCameraImport(function(new, kind)
				if kind == "trigger" then opened[new] = true end
				Changed()
			end)
		end)
		-- (Built-in triggers you've deleted: Add back, shown while there are any.)
		local addBack = ns.BuildAddBackMenu(content, function(trigger) return SceneName(ns.CAMERA_TRIGGER[trigger]) end,
			Changed)
		addBack:SetPoint("LEFT", import, "RIGHT", 6, 0)
		Tooltip(addBack, L["Bring back a built-in scene you deleted, with its settings as they were."])
		controls[#controls + 1] = addBack
	end

	-- (Who's in a row's group, as its drawer was made for: made again when it changes.)
	local function GroupSig(id)
		local trigger, copy = ns.CameraRowTrigger(id)
		return copy and "" or table.concat(ns.SceneGroupMembers(trigger.key), ",")
	end
	function grid:Refresh()
		local list = ShownRows()
		local at = {}
		for i, id in ipairs(list) do
			at[id] = i
			ns.CameraRowFollow(id) -- (its unset ticks its camera's, before its controls refresh)
			if rows[id] and rows[id].groupSig ~= GroupSig(id) then
				rows[id]:Hide()
				drawers[id]:Hide()
				rows[id], drawers[id] = nil, nil
			end
			if not rows[id] then
				MakeRow(id)
				rows[id].groupSig = GroupSig(id)
			end
		end
		for id, row in pairs(rows) do
			if not at[id] then
				row:Hide()
				drawers[id]:Hide()
				drawers[id].searchAlways = false
			end
		end
		local y, band, last = 0, 0, nil
		for i, id in ipairs(list) do
			local row, drawer = rows[id], drawers[id]
			local trigger = ns.CameraRowTrigger(id)
			if trigger ~= last then band, last = band + 1, trigger end
			row.band:SetColorTexture(1, 1, 1, band % 2 == 1 and 0.04 or 0)
			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", grid, "TOPLEFT", 0, -y)
			row:Show()
			y = y + ROW_H
			row.up:SetShown(i > 1 and ns.CameraRowTrigger(list[i - 1]) == trigger)
			row.down:SetShown(i < #list and ns.CameraRowTrigger(list[i + 1]) == trigger)
			-- (Its drawer: a closed one's settings still count for page search, which opens it.)
			drawer.searchAlways = true
			row.toggle:SetNormalTexture(opened[id] and "Interface\\Buttons\\UI-MinusButton-Up"
				or "Interface\\Buttons\\UI-PlusButton-Up")
			if opened[id] then
				drawer:ClearAllPoints()
				drawer:SetPoint("TOPLEFT", grid, "TOPLEFT", DRAWER_X, -y)
				drawer:Show()
				y = y + drawer:GetHeight() + 4
			else
				drawer:Hide()
			end
		end
		grid:SetHeight(math.max(y, 1))
	end
	controls[#controls + 1] = grid
	function ShowSceneRow(id)
		opened[id] = true
		ns.ShowHubPage("Scenes")
		grid:Refresh()
		local row = rows[id]
		if not row then return end
		if not row.flash then
			row.flash = row:CreateTexture(nil, "BACKGROUND", nil, -7)
			row.flash:SetAllPoints()
			row.flash:SetColorTexture(1, 0.82, 0, 0.3)
			local fade = row.flash:CreateAnimationGroup()
			local alpha = fade:CreateAnimation("Alpha")
			alpha:SetFromAlpha(1)
			alpha:SetToAlpha(0)
			alpha:SetStartDelay(0.4)
			alpha:SetDuration(1.4)
			fade:SetScript("OnFinished", function() row.flash:Hide() end)
			row.flash.fade = fade
		end
		C_Timer.After(0.05, function() -- (once the page has fit its height)
			local scroll = grid:GetParent():GetParent()
			local top, rowTop = grid:GetParent():GetTop(), row:GetTop()
			if scroll.SetVerticalScroll and top and rowTop then
				local range = ns.ScrollRange(scroll) or 0
				scroll:SetVerticalScroll(math.max(0, math.min(range, top - rowTop - 40)))
			end
			row.flash:Show()
			row.flash.fade:Stop()
			row.flash.fade:Play()
		end)
	end
	-- What the page's Reset puts back (and the profile modules find here):
	-- every row it can have, made or not, and the cameras' old rows their
	-- triggers' own rows follow until set.
	RecordKey(content, "cameraRows")
	for _, list in ipairs(ns.CAMERA_ROW_LISTS) do RecordKey(content, list) end
	for _, trigger in ipairs(ns.CAMERA_TRIGGERS) do
		for _, field in ipairs({ "camera", "music", "cine", "sceneOff" }) do
			if type(trigger[field]) == "string" then RecordKey(content, trigger[field]) end
		end
		if INSTANT[trigger.key] then RecordKey(content, INSTANT[trigger.key]) end
		local extra = EXTRAS[trigger.key]
		if extra then RecordKey(content, extra.list or extra.slider[1]) end
		for copy = 1, ns.CAMERA_ROW_COPIES do
			local rowKey = ns.CameraRowKey(trigger.key .. (copy > 1 and copy or ""))
			for _, list in ipairs(ns.CAMERA_ROW_LISTS) do RecordRow(content, list, rowKey) end
		end
	end
	for _, cam in ipairs(ns.CAMERA_OFF_CAMS) do
		RecordKey(content, "camAlways" .. cam[1])
		if not ns.CALM_WAIT_NEVER[cam[1]] then RecordKey(content, cam[1] .. "CalmWait") end
		for _, list in ipairs(ns.CAMERA_ROW_LISTS) do RecordRow(content, list, "cam:" .. cam[1]) end
	end

	function MakeRow(id)
		local trigger, copy = ns.CameraRowTrigger(id)
		local key, rowKey = trigger.key, ns.CameraRowKey(id)
		local row = CreateFrame("Button", nil, grid)
		row:SetSize(ROW_W, ROW_H)
		row:Hide()
		rows[id] = row
		row.band = row:CreateTexture(nil, "BACKGROUND", nil, -8)
		row.band:SetAllPoints()
		local hover = row:CreateTexture(nil, "HIGHLIGHT")
		hover:SetAllPoints()
		hover:SetColorTexture(1, 1, 1, 0.05)
		local line = row:CreateTexture(nil, "BACKGROUND")
		line:SetPoint("BOTTOMLEFT")
		line:SetPoint("BOTTOMRIGHT")
		line:SetHeight(1)
		line:SetColorTexture(1, 1, 1, 0.08)
		row:SetScript("OnClick", function() Toggle(id) end)
		local function Place(control, x)
			control:SetPoint("LEFT", row, "LEFT", x, 0)
			return control
		end
		row.up, row.down = MoveButton(row, id, -1), MoveButton(row, id, 1)

		-- Its tick: off, its trigger passes it over (the next of its rows is
		-- tried; with none, no camera).
		local on = Place(Check(row, nil, "", L["Uses this row. Untick it and its trigger skips it."],
			function(value)
				ns.SetCameraRowOn(id, value)
				Changed()
			end), ON_X)
		on.Refresh = function(self) self:SetChecked(ns.CameraRowOn(id)) end
		on.searchLabel = RowLabel(id)

		-- Its name: your own (its trigger's dimmed after it), else its trigger's
		-- and number; dimmed with no camera.
		local name = Place(Label(row, "GameFontHighlight", ""), NAME_X)
		name:SetWidth(NAME_W)
		name:SetWordWrap(false)
		name.searchSkip = true
		function row:SetName()
			local own = OwnName(id)
			if own ~= "" then
				name:SetText(own .. " |cff999999" .. RowLabel(id) .. "|r")
			else
				name:SetText(SceneName(trigger) .. (copy and " |cff999999(" .. copy .. ")|r" or ""))
			end
			name:SetAlpha((ns.CameraRowOn(id) and HasCamera(id)) and 1 or 0.5)
			self.chips:SetAlpha(ns.CameraRowOn(id) and 1 or 0.5)
		end

		-- The chips, as many as fit (hovering the row lists them all).
		local chips = Place(CreateFrame("Frame", nil, row), CHIPS_X)
		chips:SetSize(CHIPS_W, 16)
		chips.searchSkip = true
		chips.pool = {}
		row.chips = chips
		local parts -- (its When's, below)
		chips.Refresh = function()
			local list = RowChips(id, parts)
			row.chipList = list
			local x, shownChips = 0, 0
			for i, each in ipairs(list) do
				local chip = chips.pool[i]
				if not chip then
					chip = CreateFrame("Frame", nil, chips)
					chip:SetHeight(16)
					chip.back = chip:CreateTexture(nil, "BACKGROUND")
					chip.back:SetAllPoints()
					chip.text = chip:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
					chip.text:SetPoint("CENTER")
					chips.pool[i] = chip
				end
				chip.text:SetText(each[1])
				local width = math.ceil(chip.text:GetStringWidth()) + 10
				if x + width > CHIPS_W then break end
				local c = each[2]
				chip.back:SetColorTexture(c[1], c[2], c[3], 0.9)
				chip.text:SetTextColor(c[4], c[5], c[6])
				chip:SetWidth(width)
				chip:ClearAllPoints()
				chip:SetPoint("LEFT", chips, "LEFT", x, 0)
				chip:Show()
				x, shownChips = x + width + 4, i
			end
			for i = shownChips + 1, #chips.pool do chips.pool[i]:Hide() end
			row:SetName()
		end
		controls[#controls + 1] = chips

		row:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(OwnName(id) ~= "" and OwnName(id) or RowLabel(id), 1, 1, 1)
			local tip = EVENT_TIPS[key] or TIPS[key] or (trigger.custom and L["A scene of your own; open it to set its triggers and when it ends."])
			if not copy and ns.SceneGroupOf(key) then
				local names = {}
				for _, member in ipairs(ns.SceneGroupMembers(key)) do names[#names + 1] = LABELS[member] or member end
				tip = (L["Starts on any of these: %s."]):format(table.concat(names, ", "))
			end
			if tip then GameTooltip:AddLine(tip, 0.8, 0.8, 0.8, true) end
			for _, chip in ipairs(self.chipList or {}) do
				GameTooltip:AddLine("- " .. chip[1], 1, 0.82, 0)
			end
			GameTooltip:AddLine(L["Click to show or hide its settings."], 0.6, 0.6, 0.6)
			GameTooltip:Show()
		end)
		row:SetScript("OnLeave", GameTooltip_Hide)

		-- Open, copy, and (a copy) remove.
		row.toggle = Place(CreateFrame("Button", nil, row), ROW_W - 44)
		row.toggle:SetSize(14, 14)
		row.toggle:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
		row.toggle:SetScript("OnClick", function() Toggle(id) end)
		Tooltip(row.toggle, L["Show or hide this row's settings."])
		-- (Copy: two squares, one over the other, drawn here, the back one first.)
		local copyButton = SHOW_COPY and Place(CreateFrame("Button", nil, row), ROW_W - 66)
		if copyButton then
			copyButton:SetSize(16, 16)
			for i, square in ipairs({ { 0, 5 }, { 5, 0 } }) do
				local x, y = square[1], square[2]
				local edge = copyButton:CreateTexture(nil, "ARTWORK", nil, i * 2 - 2)
				edge:SetSize(11, 11)
				edge:SetPoint("TOPLEFT", x, -y)
				edge:SetColorTexture(1, 0.82, 0, 1)
				local inside = copyButton:CreateTexture(nil, "ARTWORK", nil, i * 2 - 1)
				inside:SetSize(7, 7)
				inside:SetPoint("TOPLEFT", x + 2, -y - 2)
				inside:SetColorTexture(0.1, 0.1, 0.1, 1)
			end
			copyButton:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
			Tooltip(copyButton, L["Copies this row just below, so you can give it another camera."])
			copyButton:SetScript("OnClick", function()
				local new = ns.CopyCameraRow(id)
				if new then
					opened[new] = true
					Changed()
				end
			end)
			copyButton.Refresh = function(self)
				local free = ns.FreeCameraRow(key) ~= nil
				self:SetEnabled(free)
				self:SetAlpha(free and 1 or 0.35)
			end
			controls[#controls + 1] = copyButton
		end
		-- (Every row: a copy, one of yours with its copies, or a built-in
		-- trigger's own row, which Add back brings back.)
		do
			local remove = Place(CreateFrame("Button", nil, row), ROW_W - 22)
			remove:SetSize(16, 16)
			remove:SetNormalTexture("Interface\\Buttons\\UI-StopButton")
			remove:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
			Tooltip(remove, copy and L["Remove this copy."]
				or trigger.custom and L["Delete this scene of your own, with its copies."]
				or L["Deletes this scene so it starts no camera."])
			remove:SetScript("OnClick", function()
				local function Gone()
					opened[id] = nil
					Changed()
				end
				if copy then
					ns.RemoveCameraRow(id)
					Gone()
				elseif trigger.custom then
					ns.ConfirmRemoveCustomTrigger(id, Gone)
				else
					ns.ConfirmDeleteBuiltInTrigger(key, RowLabel(id), Gone) -- (a group's members with it)
				end
			end)
		end

		-- The drawer.
		-- (What its triggers need: a group's members' too, a line each.)
		local extras = {}
		if not copy then
			for _, member in ipairs(ns.SceneGroupMembers(key)) do
				if EXTRAS[member] then extras[#extras + 1] = member end
			end
		end
		local function LineHeight(name)
			local member = name:match("^Extra:(.+)$")
			return (member and EXTRAS[member].slider) and 46 or LINE_H
		end
		local LINES = { "Name", "Camera", "When" }
		-- (Its Triggers, a line each, under the rest, for a scene of yours or a
		-- built-in one that takes them: CameraTriggerEditor.lua. When each
		-- ends is the trigger's own: the Triggers page.)
		local custom = trigger.custom and not copy
		local takesTriggers = not copy and ns.SceneTakesTriggers(key)
		local LINE_NAMES = { Name = L["Name"], Camera = L["Camera"], When = L["When"] }
		for _, member in ipairs(extras) do
			LINES[#LINES + 1] = "Extra:" .. member
			LINE_NAMES["Extra:" .. member] = EXTRAS[member][1]
		end
		local lineTop, height = {}, 4
		for _, each in ipairs(LINES) do
			lineTop[each] = height
			height = height + LineHeight(each)
		end
		local drawer = CreateFrame("Frame", nil, grid)
		drawer:SetSize(ROW_W - DRAWER_X, height + 4)
		local blockLines = 0 -- (the Triggers lines shown now)
		drawer:Hide()
		drawers[id] = drawer
		drawer.openSection = function()
			opened[id] = true
			grid:Refresh()
		end
		local drawerBack = drawer:CreateTexture(nil, "BACKGROUND")
		drawerBack:SetAllPoints()
		drawerBack:SetColorTexture(0, 0, 0, 0.3)
		local function At(lineName, control, x, dy)
			local h = LineHeight(lineName)
			control:SetPoint("LEFT", drawer, "TOPLEFT", x, -lineTop[lineName] - h / 2 + (dy or 0))
			return control
		end
		for _, each in ipairs(LINES) do
			local label = At(each, Label(drawer, "GameFontNormalSmall", LINE_NAMES[each]), 6)
			label.searchSkip = true
		end

		-- Name: your own for the row (empty: its trigger's, greyed in the box).
		local nameBox = At("Name", ns.SkinEditBox(CreateFrame("EditBox", nil, drawer, "InputBoxTemplate")),
			LABEL_W + 6)
		nameBox:SetSize(220, 20)
		nameBox:SetAutoFocus(false)
		nameBox:SetMaxLetters(40)
		nameBox.searchSkip = true
		local nameHint = nameBox:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
		nameHint:SetPoint("LEFT", 2, 0)
		nameHint:SetPoint("RIGHT", -2, 0)
		nameHint:SetJustifyH("LEFT")
		nameHint:SetWordWrap(false)
		nameBox:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
		nameBox:SetScript("OnEditFocusLost", function(self)
			local text = self:GetText():match("^%s*(.-)%s*$")
			ns.GetDB().cameraRows[id .. ".name"] = text ~= "" and text or nil
			row:SetName()
			nameHint:SetShown(text == "")
		end)
		nameBox:SetScript("OnEditFocusGained", function() nameHint:Hide() end)
		nameBox:SetScript("OnEscapePressed", function(self)
			self:SetText(OwnName(id))
			self:ClearFocus()
		end)
		nameBox.Refresh = function(self)
			if self:HasFocus() then return end
			self:SetText(OwnName(id))
			nameHint:SetText(RowLabel(id))
			nameHint:SetShown(OwnName(id) == "")
		end
		controls[#controls + 1] = nameBox
		Tooltip(nameBox, L["Your own name for this row, shown on the grid."])

		-- Camera: its camera, its Music and CineMode.
		local pick = At("Camera", CameraPick(drawer, id), LABEL_W)
		Tooltip(pick, trigger.custom and L[ns.CUSTOM_CAMERA_TIP]
			or L["The camera this row starts."])
		local x = LABEL_W + 166
		if trigger.music then
			local music = Check(drawer, nil, L["Music"], MUSIC_TIPS[key] or MUSIC_TIP, function(value)
				ns.SetCameraRowValue(id, "music", value)
				Changed()
			end)
			music.Refresh = function(self) self:SetChecked(ns.CameraRowValue(id, "music") and true or false) end
			-- (The trigger's own row: its id for /cine find, as musicCamRun.)
			if not copy and type(trigger.music) == "string" then music.settingKey = trigger.music end
			GreyUnless(music, function()
				return (key == "Death" or ns.PageSetting("musicInCinematic")) and (key == "AFK" or HasCamera(id))
			end)
			At("Camera", music, x)
			x = x + 90
		end
		if trigger.cine then
			local cine = Check(drawer, nil, "CineMode", CINE_TIP, function(value)
				ns.SetCameraRowValue(id, "cine", value)
				Changed()
			end)
			cine.Refresh = function(self) self:SetChecked(ns.CameraRowValue(id, "cine") and true or false) end
			-- (The trigger's own row: its id for /cine find, as runCine.)
			if not copy and type(trigger.cine) == "string" then cine.settingKey = trigger.cine end
			GreyUnless(cine, function() return HasCamera(id) end)
			At("Camera", cine, x)
			x = x + 100
		end
		if INSTANT[key] and not copy then
			local instant = Check(drawer, INSTANT[key], L["Fade at once"],
				L["Skips the wait before fading, so the UI fades and the camera starts moving straight away."])
			GreyUnless(instant, function() return HasCamera(id) end)
			At("Camera", instant, x)
		end

		-- When: as the Standard Frames page's rows, In combat, the places and
		-- the Calm Timer wait (a trigger's own row: its camera's until set).
		-- Flights never start in instances; the death camera can't wait or be
		-- kept out of fights (you die in one).
		local omit = { enemyShow = true, friendlyShow = true, combatShow = key == "Death" or nil }
		for where in pairs(ns.CAMERA_OFF_NEVER[ns.CameraValueMode(trigger.cameras[1])] or {}) do
			omit[where == "BGs" and "bgShow" or "instanceShow"] = true
		end
		local calmItem = key ~= "Death" and { L["Wait for the Calm Timer"],
			function() return ns.CameraRowCalm(id) end,
			function() ns.GetDB().cameraRows[id .. ".calm"] = not ns.CameraRowCalm(id) end, nil,
			L["This row's camera waits until the Calm Timer (CineMode page) has run out after a fight."] } or nil
		local function Key() return rowKey end
		local function SetAlways(value) ns.GetDB().cameraRows[id .. ".always"] = value end
		parts = ns.ListRowParts(Key, FRAME_COLUMNS, nil, SetAlways, { anyFight = true, omit = omit, calmItem = calmItem })
		local when = ns.GridRow(ns.GRID_KIT, drawer, 0, WHEN_LAYOUT, {
			band = 1,
			always = { isOn = function() return ns.CameraRowAlways(id) end, set = SetAlways,
				tip = L["This row's camera may start anywhere."] },
			menus = parts.menus,
			help = WHEN_HELP,
			follow = { key = Key, choices = FollowChoices },
			rule = { key = Key, label = function() return RowLabel(id) end, grid = parts.grid, words = parts.words,
				apply = parts.apply, changed = WhenChanged },
			changed = WhenChanged,
		})
		At("When", when, LABEL_W)

		if takesTriggers then
			local function BlockAt(line, control, x)
				control:SetPoint("LEFT", drawer, "TOPLEFT", x, -height - (line - 0.5) * LINE_H)
				return control
			end
			BlockAt(1, Label(drawer, "GameFontNormalSmall", L["Triggers"]), 6).searchSkip = true
			ns.BuildCustomTriggerLines(drawer, id, { At = At, BlockAt = BlockAt, Changed = Changed, Tooltip = Tooltip,
				x = LABEL_W, shareX = LABEL_W + 236, builtinLabel = not custom and BuiltInList(key) or nil,
				AddControl = function(control) controls[#controls + 1] = control end,
				-- (The drawer grows and shrinks with them; the rows below move.)
				resize = function(lines)
					if lines == blockLines then return end
					blockLines = lines
					drawer:SetHeight(height + lines * LINE_H + 4)
					if drawer:IsShown() then grid:Refresh() end
				end })
		end

		-- What its triggers need (its own row only; a group's members' each,
		-- named for the member where there's more than one).
		for _, member in ipairs(extras) do
			local extra, line = EXTRAS[member], "Extra:" .. member
			if extra.list then
				At(line, ListBox(drawer, extra.list, 420, extra.tip,
					extra.list == "cozyBuffs" and function() if ns.CheckIdleBuffs then ns.CheckIdleBuffs() end end or nil),
					LABEL_W + 6)
			else
				local s = extra.slider
				local label = #ns.SceneGroupMembers(key) > 1 and (LABELS[member] or member) .. ": " .. s[2] or s[2]
				local slider = At(line, Slider(drawer, s[1], label, s[3], s[4], s[5], s[6]), LABEL_W + 4, -6)
				Tooltip(slider, extra.tip or GO_TIP)
				if member ~= "Still" then GreyUnless(slider, function() return HasCamera(id) end) end
			end
		end
	end

	-- Indoors: hidden for now (true brings it back); the settings keep working
	-- at their values.
	local SHOW_INDOOR_SETTINGS = false
	if SHOW_INDOOR_SETTINGS then
		local indoorHeader = Header(content, L["Indoors"], grid, -24)
		local indoorLimits = Check(content, "indoorLimits", L["Limit the camera indoors"],
			L["Indoors, the camera modes zoom out and swing less so they don't hit walls."])
		indoorLimits:SetPoint("TOPLEFT", indoorHeader, "BOTTOMLEFT", -2, -6)
		indoorLimits:HookScript("OnClick", Refresh) -- grey out / enable the options below
		local function IfIndoorLimits(db) return db.indoorLimits end

		local indoorZoom = Slider(content, "indoorZoomOut", L["Zoom out indoors up to"], 0, 10, 0.5, L["%.1f yards"])
		indoorZoom:SetPoint("TOPLEFT", indoorLimits, "BOTTOMLEFT", 4, -26)
		Tooltip(indoorZoom, L["How far past your own distance the slow zoom may pull back indoors."])
		GreyUnless(indoorZoom, IfIndoorLimits)

		local indoorSwing = Slider(content, "indoorSwing", L["Swing indoors up to"], 0, 90, 5, "%d°")
		indoorSwing:SetPoint("TOPLEFT", indoorZoom, "BOTTOMLEFT", 0, -34)
		Tooltip(indoorSwing, L["How far either side of behind the flight, RP walk and auto-run cameras " ..
			"may swing indoors."])
		GreyUnless(indoorSwing, IfIndoorLimits)

		local indoorSweep = Check(content, "indoorNoSweep", L["No AFK camera sweep indoors"],
			L["Stops the AFK camera sweeping around you indoors, where it can hit walls."])
		indoorSweep:SetPoint("TOPLEFT", indoorSwing, "BOTTOMLEFT", -4, -14)
		GreyUnless(indoorSweep, IfIndoorLimits)
	end

	canvas:SetScript("OnShow", PageShown(Refresh, content))
	end
	MakeScenes = lazyPages.Add(canvas, "Scenes", MakeBody)
	canvas:Hide()
	RegisterSubpage(canvas, "Scenes")
end

-- The Standard Frames table under anchor: a row per frame (COMBAT_SHOW
-- items), a column per situation. Used by the Gamepad and Chat pages too.
-- ...: where the rows are (page, then section). The Chat page's rows
-- aren't frames: rows.labelWidth widens the names, rows.columnTips[c] is a
-- column's tip, rows.noHeadings leaves the headings out (a row added later
-- under a table's), rows.underHeader sits it close under a header or a
-- page switch (the one-line headings' empty top taken up), and a row's
-- alwaysOn() / setAlways(value) are its Always box's own setting.
local function ShowTable(content, anchor, rows, ...)
	-- One table: a row per frame, a column per situation.
	local LABEL_WIDTH, COLUMN_WIDTH, ROW_HEIGHT = rows.labelWidth or FRAME_LABEL_WIDTH, FRAME_COLUMN_WIDTH, 24
	local COLUMNS = FRAME_COLUMNS
	SetSection(content, (select(2, ...))) -- (its heading: the rows' section)
	local columnTop = CreateFrame("Frame", nil, content)
	columnTop:SetSize(1, 1)
	columnTop:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, rows.underHeader and ns.GRID_MENUS and 6 or -12)
	-- (The rows as dropdowns where the client has menus: GridRows.lua.)
	if ns.GRID_MENUS then
		return ns.GridTable(content, columnTop, rows, setmetatable(
			{ labelWidth = LABEL_WIDTH, rowHeight = ROW_HEIGHT, columns = COLUMNS }, { __index = ns.GRID_KIT }))
	end
	for c, column in ipairs(rows.noHeadings and {} or COLUMNS) do
		FrameHeading(content, column[1]):SetPoint("TOPLEFT", columnTop, "TOPLEFT",
			LABEL_WIDTH + (c - 1) * COLUMN_WIDTH, 0)
	end

	local lastLabel = columnTop
	-- (rows.kindHeadings: as GridRows.lua's ns.GridTable has them.)
	local gap, lastKind = 0, nil
	for r, item in ipairs(rows) do
		local kind = item.part and 2 or 1
		if rows.kindHeadings and kind ~= lastKind then
			local head = Label(content, "GameFontNormalSmall", rows.kindHeadings[kind])
			head:SetPoint("TOPLEFT", columnTop, "TOPLEFT", 0,
				lastKind and -FRAME_HEADING_HEIGHT - 4 - (r - 1) * ROW_HEIGHT - gap - 6 or -2)
			head.searchSkip = true
			if lastKind then gap = gap + ROW_HEIGHT end
			lastKind = kind
		end
		local y = -FRAME_HEADING_HEIGHT - 4 - (r - 1) * ROW_HEIGHT - gap
		local rowLabel = Label(content, "GameFontHighlight", item.label)
		rowLabel:SetPoint("TOPLEFT", columnTop, "TOPLEFT", 0, y - 5)
		rowLabel:SetWidth(LABEL_WIDTH - 4)
		rowLabel:SetJustifyH("LEFT")
		rowLabel:SetWordWrap(false)
		ShowBox(content, item, rowLabel)
		-- (No » to a row's own page, 2026-11-16: its frame's pages are tabs of one icon.)
		ns.LabelHover(content, rowLabel, item.tip)
		if ns.CINE_SHOW_SETTING[item.key] then
			RecordKey(content, ns.CINE_SHOW_SETTING[item.key]) -- (for the page's Reset)
		end
		local alwaysOn = item.alwaysOn or ns.IsCineShowOn
		for c, column in ipairs(item.alwaysOnly and { COLUMNS[1] } or COLUMNS) do
			local isOn, tableKey, needsStay = column[2], column[3], column[4]
			if c == 1 then isOn = alwaysOn end
			local alwaysTip = item.alwaysTip or item.part
				and L["Shows it whenever its frame shows, hovered or not."]
				or L["Shows it all through CineMode instead of hiding it."]
			local columnTip = rows.columnTips and rows.columnTips[c] or column[5]
			local check = Check(content, tableKey, "", c == 1 and alwaysTip or columnTip, function(value)
				local setting = c == 1 and ns.CINE_SHOW_SETTING[item.key]
				if c == 1 and item.setAlways then
					item.setAlways(value)
				elseif setting then
					ns.GetDB()[setting] = value
				else
					ns.GetDB()[tableKey][item.key] = value
				end
				if item.apply then item.apply() end
				if c == 1 then Refresh() end -- (greys the other columns)
			end)
			RecordRow(content, tableKey, item.key)
			check:SetPoint("TOPLEFT", columnTop, "TOPLEFT",
				LABEL_WIDTH + (c - 1) * COLUMN_WIDTH + (COLUMN_WIDTH - 26) / 2, y)
			check.Refresh = function(self)
				local db = ns.GetDB()
				self:SetChecked(isOn(item.key))
				-- (A row with a rule that reads: the rule decides, its ticks greyed.)
				self:SetEnabled(RowShown(item) and not ns.RuleTest(item.key) and (c == 1
					or (not alwaysOn(item.key) and (not needsStay or ns.StaysInCombat(db)))))
			end
		end
		lastLabel = rowLabel
	end
	return lastLabel -- (the last row's label, to place what comes below)
end
-- (For the pages made before it in this file: built once it's all loaded.)
ns.ShowTable = ShowTable

-- Whether a Show in row (GridRows.lua) is on anywhere at all: Always, any
-- tick of the Standard Frames page's columns, Out of combat, In a camera mode,
-- or a rule (a Visual Effects row's effect switch follows it).
function ns.RowOnAnywhere(key, always)
	if always then return true end
	for c = 2, #FRAME_COLUMNS do
		if FRAME_COLUMNS[c][2](key) then return true end
	end
	if ns.IsQuietShowOn(key) or ns.IsCamShowOn(key) then return true end
	local rules = ns.GetDB().frameRules
	return type(rules) == "table" and type(rules[key]) == "string" and rules[key]:find("%S") ~= nil
end

-- A section's name row on the Unit Frames and Standard Frames pages: a band
-- across the top of frame (BAND_HEIGHT high), clicked to open or close the
-- section (the +/- sits in the page margin). check: a tick to sit at its
-- right end ("Same as target"). nameRow:SetOpen(open) shows which it is;
-- nameRow.title is its name.
local BAND_HEIGHT = 26
local function SectionBand(frame, title, onClick, check)
	SetSection(frame:GetParent(), title)
	local nameRow = CreateFrame("Button", nil, frame)
	nameRow:SetPoint("TOPLEFT", -18, 0)
	nameRow:SetPoint("TOPRIGHT")
	nameRow:SetHeight(BAND_HEIGHT)
	local band = nameRow:CreateTexture(nil, "BACKGROUND")
	band:SetAllPoints()
	band:SetColorTexture(1, 1, 1, 0.05)
	local hover = nameRow:CreateTexture(nil, "HIGHLIGHT")
	hover:SetAllPoints()
	hover:SetColorTexture(1, 0.82, 0, 0.08)
	local icon = nameRow:CreateTexture(nil, "ARTWORK")
	icon:SetSize(14, 14)
	icon:SetPoint("LEFT", nameRow, "LEFT", 1, 0)
	nameRow.title = Label(nameRow, "GameFontNormal", title)
	nameRow.title:SetPoint("LEFT", nameRow, "LEFT", 18, 0)
	nameRow:SetScript("OnClick", onClick)
	function nameRow:SetOpen(open)
		icon:SetTexture(open and "Interface\\Buttons\\UI-MinusButton-Up" or "Interface\\Buttons\\UI-PlusButton-Up")
	end
	if check then
		-- The label hangs off the row's right edge and the box sits left of it,
		-- so the text never runs past the edge whatever its width (measuring it
		-- here came up short and cut it off).
		local text = check.Text or check.text
		text:ClearAllPoints()
		text:SetPoint("RIGHT", nameRow, "RIGHT", -6, 0)
		check:SetPoint("RIGHT", text, "LEFT", -2, 0)
		check:SetFrameLevel(nameRow:GetFrameLevel() + 2)
	end
	return nameRow
end
-- (For the pages' Addon Frame Links sections: FrameLinks.lua.)
ns.GRID_KIT.SectionBand, ns.GRID_KIT.SectionState, ns.GRID_KIT.BAND_HEIGHT = SectionBand, SectionState, BAND_HEIGHT
ns.GRID_KIT.ContentDepth, ns.GRID_KIT.FitContentHeight = ContentDepth, FitContentHeight

-- The unit frame parts' rows (under the HUD page's Unit frames rows): the lists a part's row
-- keeps its dropdowns' ticks in.
function ns.UnitPartLists()
	local lists = { "calmShow", "quietShow", "camShow" }
	for c = 2, #FRAME_COLUMNS do
		lists[#lists + 1] = FRAME_COLUMNS[c][3]
	end
	return lists
end
-- One part's row: Always (its unitPart<unit><part> setting, ticked to start
-- with), the Combat, Target and Location dropdowns and Edit, its label
-- (part[2]) indent in from the row's labelWidth to its left. title: its
-- frame's name, for the rule editor; same: its "Same as target" setting
-- (greyed while that's ticked); band: its number. The caller places the row
-- (the label goes with it). Gives the row and the label's widgets.
function ns.UnitPartRow(content, labelWidth, layout, unit, title, part, same, band, indent)
	if ns.PageBuildStep then ns.PageBuildStep() end -- (a settings page made ahead: may stop here till the next frame)
	local key = "unitPart" .. unit .. part[1]
	RecordKey(content, key)
	for _, list in ipairs(ns.UnitPartLists()) do
		RecordKey(content, list)
		RecordRow(content, list, key)
	end
	-- (Its rule too: Reset page left it, so the part went on by it. Checkup 2026-12-12.)
	RecordKey(content, "frameRules")
	RecordRow(content, "frameRules", key)
	local function Key() return key end
	local function SetAlways(value) ns.GetDB()[key] = value end
	local parts = ns.ListRowParts(Key, FRAME_COLUMNS, nil, SetAlways, { quiet = true, cam = true, anyFight = true })
	local row = ns.GridRow(ns.GRID_KIT, content, labelWidth, layout, {
		band = band, dot = true,
		always = { isOn = function() return ns.GetDB()[key] ~= false end, set = SetAlways,
			tip = L["Shows it the whole time, CineMode or not."] },
		menus = parts.menus,
		rule = { key = Key, label = function() return title .. ": " .. part[2] end,
			grid = parts.grid, words = parts.words, apply = parts.apply, changed = ns.ApplyUnitFrameParts },
		changed = ns.ApplyUnitFrameParts,
		-- (Greyed while it goes by the target's.)
		enabled = same and function() return ns.GetDB()[same] == false end or nil,
		override = function() return ns.StyleOverrideText(key) end,
	})
	row.debugName = title .. ": " .. part[2] -- (for the dev copy's page timing)
	local label = Label(content, "GameFontHighlight", part[2])
	label:SetPoint("TOPLEFT", row, "TOPLEFT", indent - labelWidth, -5)
	label:SetWidth(labelWidth - 4 - ns.GRID_DOT_ROOM - indent)
	label:SetJustifyH("LEFT")
	label:SetWordWrap(false)
	return row, label, ns.LabelHover(content, label, part[3]) -- (full name while cut short, or its tooltip)
end
-- A frame set apart from the target (its Same as target unticked): its parts'
-- rows start as the target's (keys: its parts), unless it has choices of its
-- own from before (Always changed, a dropdown or role ticked, a rule).
function ns.CopyTargetParts(unit, keys)
	local db, lists = ns.GetDB(), ns.UnitPartLists()
	for _, key in ipairs(keys) do
		local own = "unitPart" .. unit .. key
		-- (Changed, not unticked: the threat percent's starts unticked.)
		if (db[own] ~= nil and db[own] ~= ns.DEFAULTS[own]) or (db.frameRules and db.frameRules[own]) then
			return
		end
		for _, list in ipairs(lists) do
			if db[list] and db[list][own] ~= nil then return end
		end
	end
	for _, key in ipairs(keys) do
		local own, target = "unitPart" .. unit .. key, "unitPartTarget" .. key
		db[own] = db[target]
		for _, list in ipairs(lists) do
			if db[list] then db[list][own] = db[list][target] end
		end
		if db.frameRules then db.frameRules[own] = db.frameRules[target] end
	end
end
-- Whether a unit frame has a part: its frame has it (parts: its UNIT_PARTS
-- list), and it's not one only some frames have (UNIT_PART_ONLY: hit text).
function ns.UnitHasPart(unit, parts, part)
	local only = ns.UNIT_PART_ONLY[part]
	return parts[part] ~= nil and (not only or only[unit] == true)
end

-- Sub-page: the Interface hub's General (its switch over the whole hub, and every page of it as cards), and on the
-- same canvas the two icons whose rows are still a table: Other Frames in CineMode, and the Cooldown Manager's Show
-- while Style is left out (Style/CooldownPage.lua is its page else). Every other frame's: UI/ShowPages.lua.
function PageMakers.CreateCombatPanel()
	local canvas, content = CreateScrollPage()
	local title = Label(content, "GameFontNormalLarge", L["HUD"])
	title:SetPoint("TOPLEFT", 16, -16)
	local function IconName(icon) return "HUD:" .. icon.keys[1] end
	local subtitle = PageIntro(content, title, ns.GRID_MENUS
		and L["CineMode hides everything: pick which frames show, and when."]
		or L["CineMode hides everything: tick which frames show, and when."])
	content.areaChoice = "HUD:hud" -- (before its switch is made: MakeHeaderSwitch)
	local switch = PageSwitch(content, "handleFrames", L["Enable Page"],
		L["CineMode hides these frames, and shows them only when their rows say."], subtitle, function(value)
		-- (The Interface hub's General: every page of the hub with it, 2026-11-16.)
		ns.CascadeHub("UI Manager", "handleFrames", value and true or false)
		if ns.ApplyUnitFrameParts then ns.ApplyUnitFrameParts() end
		if ns.ApplyMirrorTimers then ns.ApplyMirrorTimers() end
	end)

	-- (The icons made here: a page of UI/ShowPages.lua's isn't, nor one with no row on this client.)
	local function RowsOf(key)
		local rows = {}
		for _, item in ipairs(ns.COMBAT_SHOW) do
			if (item.page or "other") == key and ns.OptionAvailable(item) and not item.key:find("^addon:") then
				rows[#rows + 1] = item
			end
		end
		return rows
	end
	local icons = {}
	for _, icon in ipairs(ns.HUD_ICONS) do
		local key = icon.keys[1]
		if icon.hud or not icon.tabOf and not ns.SHOW_PAGES[IconName(icon)] and not (key == "cdm" and ns.cooldownPage)
			and #RowsOf(key) > 0 then
			icons[#icons + 1] = icon
		end
	end
	-- (A section's switch, on a frame of its own that holds its rows, so they grey with it: made now, for its
	-- icon's dot. Off, CineMode leaves its frames alone: Frames.lua's ns.SHOW_IN_SWITCH.)
	local holders = {}
	for _, icon in ipairs(icons) do
		local key = ns.SHOW_IN_SWITCH[icon.keys[1]]
		if key then
			local holder = CreateFrame("Frame", nil, content)
			holder:SetSize(1, 1)
			holder:SetPoint("TOPLEFT")
			PageSwitch(holder, key, L["Enable Page"],
				L["CineMode hides the frames in this section, and shows them only when their rows say."], holder)
			holders[icon] = holder
		end
	end

	local MakeHud
	local function MakeBody()
		local TIPS = {
			cdm = L["CineMode hides the Cooldown Manager: pick which bars show, and when."],
			other = L["CineMode hides these frames: pick which show, and when."],
		}
		local HEADINGS = { cdm = L["Cooldown Manager"], other = L["Other"] }
		local WIDTH = ns.GRID_MENUS and ns.GridTableWidth(FRAME_LABEL_WIDTH)
			or FRAME_LABEL_WIDTH + #FRAME_COLUMNS * FRAME_COLUMN_WIDTH
		local sections = {} -- (icon -> its frame, what's on it, its last row and its tabs)
		local picked = icons[1]
		-- (Under General's switch, where its cards go.)
		local note = CreateFrame("Frame", nil, content)
		note:SetSize(WIDTH - 12, 1)
		note:SetPoint("TOPLEFT", switch, "BOTTOMLEFT", 6, -2)
		local cards

		local function Section(icon)
			local key = icon.keys[1]
			local section = { tip = TIPS[key] }
			local holder = holders[icon]
			local body = CreateFrame("Frame", nil, holder or content)
			body:SetSize(1, 1)
			body.searchAlways = true
			body.openSection = function() ns.ShowHubPage(IconName(icon)) end
			section.body = body
			if icon.tabs then
				local _, Show = ns.PageTabs(content, ns.ShowInTabs("cdm"), 1)
				section.tabs = content.pageTabs
				section.tabs.Show = Show
				content.pageTabs, content.tabbedPage = nil, nil -- (General's page keeps its title and On/Off)
				body:SetPoint("TOPLEFT", section.tabs.panel, "BOTTOMLEFT", 20, -22)
			else
				body:SetPoint("TOPLEFT", content, "TOPLEFT", 28, -22)
			end
			local heading = Label(body, "GameFontNormal", HEADINGS[key])
			heading:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -3)
			section.helpSpot = CreateFrame("Frame", nil, body)
			section.helpSpot:SetSize(18, 18)
			section.helpSpot:SetPoint("LEFT", heading, "RIGHT", 6, 0)
			local head = CreateFrame("Frame", nil, body)
			head:SetSize(WIDTH, 20)
			head:SetPoint("TOPLEFT")
			-- (The Cooldown Manager's own option in the game's settings, framed over the table.)
			local game = ns.GAME_OPTION_SHOW["HUD:" .. key] and ns.GameOptionFrame(body, "HUD:" .. key, WIDTH)
			if game then game:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -4) end
			local rows = RowsOf(key)
			rows.underHeader = not game
			local before = {}
			for _, object in ipairs({ content:GetChildren() }) do before[object] = true end
			for _, object in ipairs({ content:GetRegions() }) do before[object] = true end
			section.last = ShowTable(content, game or head, rows, "Standard Frames", HEADINGS[key])
			for _, list in ipairs({ { content:GetChildren() }, { content:GetRegions() } }) do
				for _, object in ipairs(list) do
					if not before[object] then object:SetParent(body) end
				end
			end
			sections[icon] = section
		end
		for _, icon in ipairs(icons) do
			if not icon.hud then Section(icon) end
		end

		local function Layout()
			local hud = picked.hud == true
			title:SetText(L[picked.label])
			title:SetShown(hud) -- (a section's: its table's heading names it)
			-- (The On/Off by the title is General's: MakeHeaderSwitch.)
			content.headerSwitchOff = not hud
			local header = pageSwitches[content] and pageSwitches[content].header
			if header then (content.areaDrop or header):SetShown(hud) end
			for icon, section in pairs(sections) do
				local mine = icon == picked
				section.body:SetShown(mine)
				if section.tabs then
					section.tabs.panel:SetShown(mine)
					for _, tab in ipairs(section.tabs.frames) do tab:SetShown(mine) end
					if mine then section.tabs.Show(1) end
				end
			end
			local section = sections[picked]
			content.pageTabs = section and section.tabs or nil -- (over the off card)
			note:SetShown(hud)
			-- (Every page of the hub, as every hub's General has them: made the first time it shows, the hub's icons all in.)
			if hud and not cards then
				cards = ns.AreaList(ns.lowHealthKit, content, "UI Manager", "HUD:hud")
				if cards then cards:SetPoint("TOPLEFT", note, "BOTTOMLEFT", -8, 4) end
			elseif hud then
				cards.Refresh()
			end
			if cards then cards:SetShown(hud) end
			-- (The page's "?": by the title, or by the section's heading.)
			local help = content.pageHelp
			if help then
				help.liveTip = section and section.tip or nil
				if section then
					menu.TitleLineLeave(content, help)
					help:ClearAllPoints()
					help:SetPoint("CENTER", section.helpSpot)
					help:SetFrameLevel(section.body:GetFrameLevel() + 5)
				elseif not menu.TitleLineBack(content) then
					help:ClearAllPoints()
					help:SetPoint("LEFT", title, "RIGHT", 6, 0)
				end
			end
			FitContentHeight(content)
		end
		function ns.PickFramesIcon(icon)
			picked = icon
			Layout()
		end
		resetHooks[content] = Layout
		Layout()
		canvas:SetScript("OnShow", PageShown(function()
			Refresh()
			Layout()
		end, content))
	end
	MakeHud = lazyPages.Add(canvas, "HUD", MakeBody)
	canvas.hubTabs = {}
	for _, icon in ipairs(icons) do
		canvas.hubTabs[#canvas.hubTabs + 1] = {
			name = IconName(icon), label = icon.label, section = icon.section, before = icon.before, last = icon.last, own = true,
			showIn = icon.tabs, dev = icon.dev, -- (dev: its red X, as a dev page's)
			noDot = not (icon.hud or holders[icon]), switchLabel = holders[icon] and icon.label or "HUD", switchFrame = holders[icon],
			-- (its own picture, 2026-11-16; the HUD's and Other's your faction's banner)
			icon = icon.icon or function()
				return UnitFactionGroup("player") == "Horde" and "Interface\\Icons\\INV_BannerPVP_01"
					or "Interface\\Icons\\INV_BannerPVP_02"
			end,
			onSelect = function()
				if MakeHud("its icon picked") and ns.PickFramesIcon then ns.PickFramesIcon(icon) end
			end,
		}
	end
	canvas:Hide()
	RegisterSubpage(canvas, L["Standard Frames"], L["HUD"])
end

-- Sub-page: quality of life, small helpers grouped by section (General, ...).
-- Sections and options only for one client show only there.
function PageMakers.CreateQualityPanel()
	local canvas, content, title, switch
	-- (Quality of Life left out, Modules.lua, 2026-12-05: its General, Hunter
	-- and Druid pages aren't made; Addon Support's, the Addons hub's, is.)
	if ns.ModuleLoaded("qol") then
	canvas, content = CreateScrollPage()

	title = Label(content, "GameFontNormalLarge", L["General"])
	title:SetPoint("TOPLEFT", 16, -16)

	local subtitle = PageIntro(content, title, L["Small helpers for getting around the world."])
	-- Load Quality of Life (2026-12-05, Modules.lua): its top line's Load
	-- button (ns.LoadPartButton); left out, from the next reload none of its
	-- code runs and its pages and wheels are gone; it's loaded again from
	-- Cinematic > Settings > Unloaded.
	ns.LoadPartButton(content, "qol")
	-- (Only the hub's other pages as cards since 2026-12-06, the user: "all of
	-- this being at the bottom of this page doesnt make sense". Its groups and
	-- its switch: the Settings page below, first in the Helpers band.)
	local generalCanvas, generalContent, generalIntro = canvas, content, subtitle
	lazyPages.Add(canvas, "General", function()
		local cards = ns.HubCards(generalContent, "Quality of life", "General", 600, { compact = true })
		if cards then cards:SetPoint("TOPLEFT", generalIntro, "BOTTOMLEFT", 0, -16) end
		generalCanvas:SetScript("OnShow", PageShown(function()
			Refresh()
			if cards then cards.Refresh() end
		end, generalContent))
	end)
	canvas:Hide()
	-- (Quality of life's first page: "General" there.)
	RegisterSubpage(canvas, "General")

	-- Sub-page: Settings (id "Quality Settings"), the helpers for any
	-- character: windows, gear and talents, chat, login, text on screen.
	canvas, content = CreateScrollPage()
	title = Label(content, "GameFontNormalLarge", L["Settings"])
	title:SetPoint("TOPLEFT", 16, -16)
	subtitle = PageIntro(content, title, L["Small changes to the game's windows, chat and text on screen."])
	switch = PageSwitch(content, "handleQuality", L["Enable Page"],
		L["Turns this page's helpers on or off."], subtitle, function()
		if ns.RefreshTalentLink then ns.RefreshTalentLink() end
		if ns.RefreshTalentCalc then ns.RefreshTalentCalc() end
		if ns.RefreshAhDressUp then ns.RefreshAhDressUp() end
		-- (Audit 2026-11-25: the XP bar's "(N left)" and the windows' drag strips follow it too.)
		if ns.RefreshXpLeft then ns.RefreshXpLeft() end
		if ns.RefreshPanelStrips then ns.RefreshPanelStrips() end
	end)

	-- (Each page's body below is made the first time the page is needed, not
	-- at login: lazyPages, 2026-12-03, Tools/lazy-pages-plan.md. Not indented a
	-- step more, to keep the change small.)
	local settingsCanvas, settingsContent, settingsSwitch = canvas, content, switch -- (the next pages reuse those)
	lazyPages.Add(canvas, "Quality Settings", function()
	local canvas, content, switch = settingsCanvas, settingsContent, settingsSwitch
	local stack = Stack(switch, "check")
	-- (Grouped 2026-11-23: was one long list.)
	stack:Header(content, L["Windows"])
	-- (CenterPanels.lua.)
	local centerPanels = stack:Add(Check(content, "centerPanels", L["Open windows clear of your character"],
		L["Moves game windows away from the left edge so your character stays in view."]), "check")
	centerPanels:HookScript("OnClick", Refresh) -- grey out / enable the option below
	local middle = stack:Add(Check(content, "centerPanelsMiddle", L["Dead center instead"],
		L["Opens them in the very middle of the screen."]), "check", 24)
	GreyUnless(middle, function(db) return db.centerPanels end)
	stack:Add(Check(content, "dragPanels", L["Drag windows to move them"],
		L["Lets you drag the game's windows to move them."]), "check")
	local putBack = ns.PanelButton(content)
	putBack:SetSize(160, 22)
	putBack:SetText(L["Put windows back"])
	Tooltip(putBack, L["Forget where you dragged the windows, so each opens in its usual place again."]
		.. " " .. L["Quest Vision's list of replies and its bubble too."])
	putBack:SetScript("OnClick", function()
		if ns.ForgetPanelSpots then
			ns.ForgetPanelSpots()
		end
	end)
	stack:Add(putBack, "label", 24)
	stack:Add(Check(content, "reloadKeepWindows", L["Keep windows open across a reload"],
		L["Reopens the windows you had open after a reload."]), "check")
	-- (AhDressUp.lua; WoW Forever only.)
	if not ns.isRetail then
		stack:Add(Check(content, "ahDressUp", L["Dressing room beside the Auction House"],
			L["Ctrl+Click an auction to see it on you without the Auction House closing."],
			function(value)
				ns.GetDB().ahDressUp = value
				if ns.RefreshAhDressUp then
					ns.RefreshAhDressUp()
				end
			end), "check")
	end
	stack:Header(content, L["Gear and talents"])
	-- (DragEquip.lua.)
	stack:Add(Check(content, "dragEquipCharacter", L["Open the character window when dragging gear out of your bags"],
		L["Opens the character window when you drag gear out of your bags."]
		.. (issecretvalue and "\n\n" .. L["Off by default because it can cause harmless errors in error-catching addons."] or "")), "check")
	-- (TalentLink.lua; WoW Forever only.)
	if not ns.isRetail then
		stack:Add(Check(content, "talentLink", L["Talents button when inspecting someone"],
			L["Adds a button to view the talents of someone you inspect."],
			function(value)
				ns.GetDB().talentLink = value
				if ns.RefreshTalentLink then
					ns.RefreshTalentLink()
				end
			end), "check")
		-- (TalentCalc.lua.)
		stack:Add(Check(content, "talentCalc", L["Talent calculator button on the talents window"],
			L["Adds a talent calculator button to your talents window to plan a build."],
			function(value)
				ns.GetDB().talentCalc = value
				if ns.RefreshTalentCalc then
					ns.RefreshTalentCalc()
				end
			end), "check")
	end
	stack:Header(content, L["Chat"])
	-- (ChatCopy.lua.)
	stack:Add(Check(content, "chatCopyButton", L["Copy chat button"],
		L["Adds an icon to chat windows to copy their text."]), "check")
	local keepChat = stack:Add(Check(content, "chatHistory", L["Keep chat history"],
		L["Chat windows bring back their last lines after a reload or login."]), "check")
	keepChat:HookScript("OnClick", Refresh) -- grey out / enable the option below
	local chatTime = stack:Add(Check(content, "chatHistoryTime", L["Show the time on those lines"],
		L["Puts the time at the start of brought-back lines."]), "check", 24)
	GreyUnless(chatTime, function(db) return db.chatHistory end)
	stack:Add(Check(content, "chatKeepTab", L["Keep the chat tab picked"],
		L["The chat tab you had picked is picked again after a reload or login."]), "check")
	stack:Header(content, L["Login and reload"])
	-- (Camera.lua: none with Cameras left out, Modules.lua. Audit 2026-11-25: they showed, doing nothing.)
	if ns.ModuleLoaded("cameras") then
		local loginZoom = stack:Add(Check(content, "loginZoom", L["Reset the zoom on login and /reload"],
			L["The camera zooms to the distance below when you log in or reload."]), "check")
		loginZoom:HookScript("OnClick", Refresh) -- grey out / enable the slider below
		local loginDistance = stack:Add(Slider(content, "loginZoomDistance", L["Zoom to"], 2, 39, 0.5,
			L["%.1f yards"]), "slider", 24)
		Tooltip(loginDistance, L["The camera distance to start at."])
		GreyUnless(loginDistance, function(db) return db.loginZoom end)
	end
	-- (Reload.lua.)
	stack:Add(Check(content, "reloadButton", L["Reload button on the screen"],
		L["A button at the top of the screen that reloads the UI in one click."]), "check")
	-- (AddonListAll.lua.)
	stack:Add(Check(content, "addonListAll", L["Open the AddOns list on All"],
		L["The game's AddOns list starts on All instead of just this character."]), "check")
	stack:Header(content, L["Text on screen"])
	-- (XpLeft.lua.)
	stack:Add(Check(content, "xpLeft", L["Show XP left to level"],
		L["Shows how much XP you still need for the next level."],
		function(value)
			KeyPut("xpLeft", value)
			if ns.RefreshXpLeft then ns.RefreshXpLeft() end
		end), "check")
	-- (On the CineMode page until 2026-11-13.)
	local combatText = Check(content, "hideCombatText", L["Hide combat text out of combat"],
		L["Hides floating damage and healing numbers in CineMode out of combat."])
	stack:Add(combatText, "check")

	-- (Hide all floating text, XP too: on the Style hub's Combat Text Style
	-- page since 2026-11-10, CombatTextStyle.lua.)

	-- (Hide error messages: an Interface row and the Error Messages page since
	-- 2026-12-11, UI/ErrorText.lua.)
	canvas:SetScript("OnShow", PageShown(Refresh, content))
	end)
	canvas:Hide()
	RegisterSubpage(canvas, "Quality Settings", L["Settings"])

	-- (Not on retail, which has no ammo. Hunters only since 2026-12-05 (the
	-- user, "do the hunter page"), as Druid's: HunterAmmo.lua only runs on
	-- hunters. A class the game doesn't say yet keeps the page.)
	if not ns.isRetail and (select(2, UnitClass("player")) or "HUNTER") == "HUNTER" then
		canvas, content = CreateScrollPage()
		title = Label(content, "GameFontNormalLarge", L["Hunter"])
		title:SetPoint("TOPLEFT", 16, -16)
		-- (The "?" is what the page's on/off switch is drawn beside: without it
		-- the switch was never shown, a player's report 2026-12-15, B70.)
		local intro = PageIntro(content, title, L["Helpers for hunters: ammo, the quiver and your pet."])
		switch = PageSwitch(content, "handleHunter", L["Enable Page"],
			L["Turns the Hunter helpers on or off."], intro, function()
			-- (Audit 2026-11-25: a vendor's Fill buttons and the right-click pull follow it at once.)
			if ns.RefreshHunterFill then ns.RefreshHunterFill() end
			if ns.RefreshHunterPull then ns.RefreshHunterPull() end
		end)
		local hunterCanvas, hunterContent, hunterSwitch = canvas, content, switch
		lazyPages.Add(canvas, "Hunter", function()
		local canvas, content, switch = hunterCanvas, hunterContent, hunterSwitch
		local stack = Stack(switch, "check")
		-- (Hunter.lua: Classic Era only. WoW Forever has the game's own setting.)
		if ns.isClassicEra then
			stack:Add(Check(content, "hunterRightClickShot", L["Right click attack also uses Auto-shot"],
				L["Right-clicking an enemy uses Auto Shot when it's far enough away."]), "check")
		end
		-- (HunterAmmo.lua.)
		stack:Add(Check(content, "hunterAmmoSort", L["Smallest ammo stack first after Clean Up Bags"],
			L["Moves the smallest ammo stack first after Clean Up Bags, so it's shot first."]), "check")
		stack:Add(Check(content, "hunterQuiverFill", L["Fill quiver button at vendors"],
			L["Adds a Fill button at vendors that fills your quiver with ammo."]), "check")
		-- (Pet happiness, Frames.lua. Off to start with.)
		local pet = Check(content, "petUnhappyShow", L["Show the pet frame when your pet isn't happy"],
			L["Keeps your pet frame up while your pet isn't happy."])
		stack:Add(pet, "check")
		pet:HookScript("OnClick", Refresh) -- grey out / enable the option below
		local petCam = Check(content, "petUnhappyHideInCam", L["Hide in camera modes"],
			L["The pet frame fades with the UI while a camera mode runs."])
		stack:Add(petCam, "check", 16)
		GreyUnless(petCam, function(db) return db.petUnhappyShow end)
		canvas:SetScript("OnShow", PageShown(Refresh, content))
		end)
		canvas:Hide()
		RegisterSubpage(canvas, "Hunter")
	end

	-- (Druid.lua. Druids only, gated fully: the user, 2026-12-02. Druid.lua
	-- makes ns.IsDruidPlayer only where the class may be a druid.)
	if ns.IsDruidPlayer and ns.IsDruidPlayer() and ns.DruidBarChoices and ns.DruidButtonChoices then
		canvas, content = CreateScrollPage()
		title = Label(content, "GameFontNormalLarge", L["Druid"])
		title:SetPoint("TOPLEFT", 16, -16)
		local intro = PageIntro(content, title, L["Helpers for druids: Cat Form and Prowl."])
		switch = PageSwitch(content, "handleDruid", L["Enable Page"],
			L["Turns the Druid helpers on or off."], intro, function()
			if ns.RefreshDruidProwl then ns.RefreshDruidProwl() end
		end)
		-- (Built at login: druids only, and Dev/DruidProwlTest.lua reads its rows.)
		local stack = Stack(switch, "check")
		stack:Add(Check(content, "druidCatProwl", L["Cat Form and Prowl on one key"],
			L["One key for Cat Form, then Prowl."], function(value)
				ns.GetDB().druidCatProwl = value
				if ns.RefreshDruidProwl then ns.RefreshDruidProwl() end
			end), "check")
		-- (When Prowl goes, the user 2026-12-02: on letting go, or on the next
		-- press, which never misses but always takes two.)
		local function Remake() if ns.RefreshDruidProwl then ns.RefreshDruidProwl() end end
		local when = Dropdown(content, "druidProwlWhen", {
			{ value = "up", text = L["When you let go"] },
			{ value = "next", text = L["On your next press"] },
		}, 160, Remake)
		if when then
			when.inlineName = L["Prowl"]
			stack:Add(when, "dropdown", 24)
			Tooltip(when, L["When you let go: held a moment, one press; a quick tap needs a second press. On your next press: always two presses."])
			ns.druidProwlWhenRow = when -- (Dev/DruidProwlTest.lua)
		end
		-- (An action bar slot's keys, borrowed on druids: the same keys on every
		-- character, the user 2026-12-02. None till picked.)
		local function Borrow() if ns.RefreshDruidProwl then ns.RefreshDruidProwl() end end
		local bar = Dropdown(content, "druidProwlBar", ns.DruidBarChoices, 160, Borrow)
		if bar then
			bar.inlineName = L["Use the key of"]
			stack:Add(bar, "dropdown", 24)
			Tooltip(bar, L["On druids, this action bar slot's key does Cat Form, then Prowl. Your other characters keep it as it is."])
			local slot = Dropdown(content, "druidProwlButton", ns.DruidButtonChoices, 160, Borrow)
			if slot then
				slot.inlineName = L["Slot"]
				stack:Add(slot, "dropdown", 24)
				GreyUnless(slot, function(db) return db.druidProwlBar ~= "" end)
			end
			ns.druidProwlBarRow, ns.druidProwlSlotRow = bar, slot -- (Dev/DruidProwlTest.lua)
		end
		-- (Or a key of its own, bound here only: no Bindings.xml row, which every class would see.)
		local prowlKey = ns.lowHealthKit.CreateKeybindButton(content, ns.DRUID_PROWL_ACTION, 1)
		prowlKey.inlineName = L["Or its own key"]
		stack:Add(prowlKey, "dropdown", 24)
		ns.druidProwlKeyRow = prowlKey -- (Dev/DruidProwlTest.lua)
		canvas:SetScript("OnShow", PageShown(Refresh, content))
		canvas:Hide()
		RegisterSubpage(canvas, "Druid")
	end
	end -- (Quality of Life's pages)

	-- Addon Support: a section for each addon Cinematic has a rule of its own
	-- for, shown only with that addon loaded; the page only with one of them.
	-- (Here, not a function of its own: this file's near the 200 locals cap.)
	do
		local function RefreshPlates()
			if ns.RefreshPlateLook and C_NamePlate and C_NamePlate.GetNamePlates then
				for _, plate in ipairs(C_NamePlate.GetNamePlates()) do ns.RefreshPlateLook(plate) end
			end
		end
		local SUPPORT = {
			-- (Support/Questie.lua; the icons' pin in PlateParts' RefreshQuestIcon.)
			{ addon = "Questie", label = "Questie", build = function(page, list)
				list:Add(Check(page, "questieMoveIcons", L["Move Questie's nameplate icons"],
					L["Moves Questie's quest icons beside the name, where Cinematic's quest mark goes."], function(value)
						KeyPut("questieMoveIcons", value)
						RefreshPlates()
					end), "check")
			end },
			-- (Its Nameplates' Show quest icons; moved by Plates/PlateQuestMarks.lua.)
			{ addon = "EnhanceQoL", label = "EnhanceQoL", build = function(page, list)
				list:Add(Check(page, "eqolMoveIcons", L["Move EnhanceQoL's nameplate quest marks"],
					L["Keeps EnhanceQoL's quest marks up, beside the name where Cinematic's would go."],
					function(value)
						KeyPut("eqolMoveIcons", value)
						RefreshPlates()
					end), "check")
			end },
			-- (Its Quest Indicator, moved the same way.)
			{ addon = "BetterBlizzPlates", label = "Better Blizz Plates", build = function(page, list)
				list:Add(Check(page, "bbpMoveIcons", L["Move Better Blizz Plates' quest icons"],
					L["Moves its quest icons beside the name when only the name shows."],
					function(value)
						KeyPut("bbpMoveIcons", value)
						RefreshPlates()
					end), "check")
			end },
		}
		local have = {}
		for _, each in ipairs(SUPPORT) do
			-- (Will load: built as Cinematic loads, before addons later in the alphabet are in.)
			if ns.AddOnWillLoad(each.addon) then have[#have + 1] = each end
		end
		if #have > 0 then
			canvas, content = CreateScrollPage()
			title = Label(content, "GameFontNormalLarge", L["Addon Support"])
			title:SetPoint("TOPLEFT", 16, -16)
			local intro = PageIntro(content, title, L["Settings for how Cinematic works with your other addons."])
			switch = PageSwitch(content, "handleAddonSupport", L["Enable Page"],
				L["Turns Cinematic's support for your other addons on or off."], intro, RefreshPlates)
			local supportCanvas, supportContent, supportSwitch = canvas, content, switch
			lazyPages.Add(canvas, "Addon Support", function()
				local stack = Stack(supportSwitch, "check")
				-- (Its own icon in the Addons hub since 2026-11-17, not Addon Frames' last tab.)
				for _, each in ipairs(have) do
					stack:Header(supportContent, each.label)
					each.build(supportContent, stack)
				end
				supportCanvas:SetScript("OnShow", PageShown(Refresh, supportContent))
			end)
			canvas:Hide()
			RegisterSubpage(canvas, "Addon Support")
		end
	end
end

-- Sub-page: fishing (casting with right-click or a gamepad button, the cast bar).
function PageMakers.CreateFishingPanel()
	local canvas, content = CreateScrollPage()

	local title = Label(content, "GameFontNormalLarge", L["Fishing"])
	title:SetPoint("TOPLEFT", 16, -16)

	local subtitle = PageIntro(content, title,
		L["Cast and reel in with the mouse or a gamepad, in CineMode or not."])

	local switch = PageSwitch(content, "handleFishing", L["Enable Page"],
		L["Right-click casts Fishing again and the Fishing cast bar hides, as this page says."], subtitle)

	-- (Everything below is made the first time the page is needed, not at
	-- login: lazyPages, 2026-12-03, Tools/lazy-pages-plan.md. Not indented a
	-- step more, to keep the change small.)
	local function MakeBody()
	local stack = Stack(switch, "check")
	stack:Header(content, L["Casting"])
	stack:Add(Check(content, "hideFishingCastBar", L["Hide the Fishing cast bar"],
		L["Hides your cast bar while you're fishing."]),
		"check")
	-- What casts with a pole equipped: ticks, each its own setting (Camera.lua:
	-- right-click, the keys bound to the game's Interact with Target and Jump,
	-- the extra mouse buttons).
	local CAST_WITH = {
		{ key = "fishRightClickCast", text = L["Right-click"] },
		{ key = "fishInteractCast", text = L["Interact key"] },
		{ key = "fishJumpCast", text = L["Jump key"] },
		{ key = "fishMouse3Cast", text = L["Middle mouse button"] },
		{ key = "fishMouse4Cast", text = L["Mouse button 4"] },
		{ key = "fishMouse5Cast", text = L["Mouse button 5"] },
	}
	local CAST_WITH_TIP = L["With a fishing pole equipped, these cast Fishing when nothing is near."]
	local castLabel = stack:Add(Label(content, "GameFontHighlight", L["Cast with"]), "label")
	local okMenu, castWith = ns.MenuDropdown(content)
	if okMenu and castWith and castWith.SetupMenu then
		castWith:SetWidth(200)
		-- (Found by its name and key, not the ticks it shows.)
		castLabel.searchSkip = true
		castWith.searchLabel = L["Cast with"]
		castWith.searchEdges = { top = castLabel, bottom = castWith, left = castWith, right = castWith }
		castWith:SetupMenu(function(_, root)
			for _, choice in ipairs(CAST_WITH) do
				root:CreateCheckbox(choice.text,
					function()
						local db = ns.GetDB()
						return db ~= nil and db[choice.key] and true or false
					end,
					function()
						local db = ns.GetDB()
						db[choice.key] = not db[choice.key]
						Refresh() -- (grey out / enable the options below)
						return MenuResponse and MenuResponse.Refresh
					end)
			end
		end)
		if castWith.SetSelectionText then
			castWith:SetSelectionText(function()
				local db, ticked = ns.GetDB(), {}
				for _, choice in ipairs(CAST_WITH) do
					if db and db[choice.key] then ticked[#ticked + 1] = choice.text end
				end
				return #ticked > 0 and table.concat(ticked, ", ") or L["Off"]
			end)
		end
		castWith.Refresh = function(self) self:GenerateMenu() end
		castWith.settingKey = "fishRightClickCast" -- (its id for /cine find: the first tick's)
		controls[#controls + 1] = castWith
		for _, choice in ipairs(CAST_WITH) do RecordKey(content, choice.key) end
		stack:Add(castWith, "dropdown")
		Tooltip(castWith, CAST_WITH_TIP)
	else
		for _, choice in ipairs(CAST_WITH) do
			stack:Add(Check(content, choice.key, choice.text, CAST_WITH_TIP, function(value)
				ns.GetDB()[choice.key] = value
				Refresh()
			end), "check")
		end
	end
	-- (They apply to the gamepad button too.)
	local function IfRecast(db)
		return db.fishRightClickCast or db.fishInteractCast or db.fishJumpCast
			or db.fishMouse3Cast or db.fishMouse4Cast or db.fishMouse5Cast
			or (C_GamePad ~= nil and db.fishGamepadCast)
	end
	local delay = stack:Add(Slider(content, "fishRecastDelay", L["Wait after a cast ends"], 0, 3, 0.1,
		L["%.1f sec"]), "slider")
	Tooltip(delay, L["How long after a cast ends before right-click casts again."])
	GreyUnless(delay, IfRecast)
	local missPause = stack:Add(Slider(content, "fishMissPause", L["Pause after a missed cast"], 0, 30, 1,
		function(value) return value == 0 and L["Off"] or (L["%d sec"]):format(value) end), "slider")
	Tooltip(missPause, L["After a failed cast, right-click goes back to normal for this long."])
	GreyUnless(missPause, IfRecast)
	stack:Add(Check(content, "fishRightClickReel", L["Reel in with same key/click"],
		L["Reels in with the same click or key you cast with."]), "check")

	-- Gamepad mode: a gamepad button does what right-click does.
	if C_GamePad then
		local padCast = stack:Add(Check(content, "fishGamepadCast", L["Gamepad: a button casts too"],
			L["In gamepad mode, the button below casts Fishing like right-click does."]), "check")
		padCast:HookScript("OnClick", Refresh) -- grey out / enable the button choice (and the options above)
		local function IfPadCast(db) return db.fishGamepadCast end
		local PAD_BUTTONS = {
			-- (By where the button sits: pads print different letters there.)
			{ value = "PAD3", text = L["Left face button (Xbox X)"] },
			{ value = "PAD4", text = L["Top face button (Xbox Y)"] },
			{ value = "PAD1", text = L["Bottom face button (Xbox A)"] },
			{ value = "PAD2", text = L["Right face button (Xbox B)"] },
		}
		local BUTTON_TIP = L["The gamepad button that casts Fishing."]
		local button = Dropdown(content, "fishGamepadKey", PAD_BUTTONS, 200)
		if button then
			stack:Add(button, "dropdown", 24)
			Tooltip(button, BUTTON_TIP)
			GreyUnless(button, IfPadCast)
		else
			for _, choice in ipairs(PAD_BUTTONS) do
				GreyUnless(stack:Add(Choice(content, "fishGamepadKey", choice.value, choice.text, BUTTON_TIP),
					"check", 24), IfPadCast)
			end
		end
	end

	-- (Camera.lua: the volumes go up as a Fishing cast starts, back after.)
	stack:Header(content, L["Sound"])
	local volume = stack:Add(Check(content, "fishVolume", L["Louder while fishing"],
		L["Turns the game's volume up while your bobber is out, so you hear a bite."]), "check")
	volume:HookScript("OnClick", function()
		if not ns.db.fishVolume and ns.FishVolumeRestore then ns.FishVolumeRestore() end
		Refresh()
	end)
	local function IfVolume(db) return db.fishVolume end
	local master = stack:Add(Slider(content, "fishMasterVolume", L["Master volume"], 0, 100, 5, "%d%%", 100),
		"slider")
	Tooltip(master, L["The game's master volume while you fish."])
	GreyUnless(master, IfVolume)
	local effects = stack:Add(Slider(content, "fishSfxVolume", L["Sound effects volume"], 0, 100, 5, "%d%%", 100),
		"slider")
	Tooltip(effects, L["The game's sound effects volume while you fish. The splash of a bite is a sound effect."])
	GreyUnless(effects, IfVolume)
	local background = stack:Add(Check(content, "fishVolumeBackground", L["Sound in the background too"],
		L["Keeps the game's sound playing in the background while you fish."]), "check", 16)
	GreyUnless(background, IfVolume)

	canvas:SetScript("OnShow", PageShown(Refresh, content))
	end
	lazyPages.Add(canvas, "Fishing", MakeBody)
	canvas:Hide()
	RegisterSubpage(canvas, "Fishing")
end

-- Folder tabs (Heal Vision's and the Standard Frames, Unit Frames and
-- Nameplate & Names pages'): the picked one taller, lit, a gold top, in the
-- panel's colour with no line between, so they look one piece; the rest dark
-- behind. The panel's top edge runs either side of the picked tab. list:
-- { text, tip } each; onClick(i); width: each tab's (nil: to fit its text);
-- maxWidth: past it they wrap onto rows, the picked one's row next to the
-- panel (nil: one row). Gives the panel (the caller places and sizes it), the
-- tabs (hidden ones are left out), Show(i) to light tab i and lay out those
-- shown, the base (the caller puts it at the panel's
-- top left: the bottom row's bottom left) and how high the tabs reach above it.
ns.FOLDER_TAB_HEIGHT = 20
-- A tick flipped as a click on it would (its key's first one that can be
-- clicked now; greyed ones left), every page refreshed after.
-- The switch a held one is off with: the first one up its chain that's off
-- (Style > General's Enable Style over a Style tab's), as an id /cine find
-- opens; nil when none is (its feature off, a part left out). A click or a
-- hover on a tab's switch only, ten steps at most. Support 2026-12-23: a
-- player with Enable Style off found the Style tabs' switches dead and
-- didn't know where the one over them was.
function ns.HeldMasterKey(key)
	local db = ns.GetDB()
	local master, steps = key and ns.PageSwitchOf(key), 0
	while master and db and steps < 10 do
		if db[master] == false then return master end
		master, steps = ns.PageSwitchOf(master), steps + 1
	end
end
function ns.FlipSettingKey(key)
	for _, control in ipairs(controls) do
		if control.settingKey == key and control.IsEnabled and control:IsEnabled() then
			control:SetChecked(not KeyGet(key))
			control:GetScript("OnClick")(control, "LeftButton")
			if PlaySound and SOUNDKIT then
				PlaySound(KeyGet(key) and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
			end
			Refresh()
			return true
		end
	end
end
function ns.FolderTabs(parent, list, onClick, width, maxWidth, onRightClick)
	local TAB_H, TAB_GAP = ns.FOLDER_TAB_HEIGHT, 3
	local PANEL_BG, TAB_BG = { 0.12, 0.12, 0.13, 0.9 }, { 0.04, 0.04, 0.05, 0.9 }
	local EDGE, DIM_EDGE = { 0.42, 0.42, 0.42, 1 }, { 0.22, 0.22, 0.22, 1 }
	-- (list.pills: look C's rounded tabs (ns.RoundBox), a gap between them and no frame round the
	-- page, 2026-12-11. The panel's lines and ground drawn clear: what places and sizes it is kept.)
	local pills = list.pills and ns.RoundBox and true or false
	local C = ns.LOOK_C
	if pills then
		PANEL_BG, EDGE = { 0, 0, 0, 0 }, { 0, 0, 0, 0 }
		TAB_GAP = 6
	end
	-- (Look D, 2026-12-11: the pills one segmented bar across the page, the user's "the buttons have no life
	-- to them": a rounded ground under them all, each the same width with its icon (each.icon) and a gold
	-- dot while its page holds changes of yours (each.changed()); the picked one a warm fill. Nameplate
	-- Style's sections. Made once; painted again on a pick, a hover or a change, never per frame.)
	local SEG_H, SEG_PAD = 30, 4
	local segBar
	if pills then
		segBar = CreateFrame("Frame", nil, parent)
		segBar:SetFrameLevel(parent:GetFrameLevel() + 1)
		segBar.searchSkip, segBar.zoomSkip = true, true
		ns.RoundBox(segBar, C.GROUND, C.EDGE, 10)
	end
	local SEG_FILL, SEG_EDGE, CLEAR = { 0.23, 0.19, 0.08 }, { 1, 0.82, 0, 0.35 }, { 0, 0, 0, 0 }
	if segBar then
		list.allIcons = #list > 0
		for _, each in ipairs(list) do if not each.icon then list.allIcons = false end end
	end
	local panel = CreateFrame("Frame", nil, parent)
	panel:SetFrameLevel(parent:GetFrameLevel()) -- (under the settings on it)
	-- (A framed box around the tab's settings: what's in it must stay in it,
	-- the layout check's past-its-box. A 1 px panel, just the line under the
	-- tabs, isn't one: Style/PageShots.lua skips those.)
	panel.layoutBox = true
	local function Line(frame, color)
		local line = frame:CreateTexture(nil, "BORDER")
		line:SetColorTexture(unpack(color))
		-- (Off the pixel grid: snapped, a line this thin can round to nothing
		-- on some rows, like the panel's bottom under the Keybinds rows.)
		if line.SetSnapToPixelGrid then line:SetSnapToPixelGrid(false) end
		if line.SetTexelSnappingBias then line:SetTexelSnappingBias(0) end
		return line
	end
	local panelBg = panel:CreateTexture(nil, "BACKGROUND")
	panelBg:SetAllPoints()
	panelBg:SetColorTexture(unpack(PANEL_BG))
	local leftEdge, rightEdge, bottomEdge = Line(panel, EDGE), Line(panel, EDGE), Line(panel, EDGE)
	leftEdge:SetPoint("TOPLEFT")
	leftEdge:SetPoint("BOTTOMLEFT")
	leftEdge:SetWidth(1)
	rightEdge:SetPoint("TOPRIGHT")
	rightEdge:SetPoint("BOTTOMRIGHT")
	rightEdge:SetWidth(1)
	bottomEdge:SetPoint("BOTTOMLEFT")
	bottomEdge:SetPoint("BOTTOMRIGHT")
	bottomEdge:SetHeight(1)
	local topLeft, topRight = Line(panel, EDGE), Line(panel, EDGE)
	topLeft:SetHeight(1)
	topRight:SetHeight(1)
	-- The panel's edges one screen pixel thick, whatever the scale (a fixed 1
	-- is less than a pixel in the settings), worked out each time it shows.
	local function EdgeThickness()
		local scale = panel:GetEffectiveScale()
		if not (PixelUtil and PixelUtil.GetPixelToUIUnitFactor and scale and scale > 0) then return end
		local px = math.max(1, PixelUtil.GetPixelToUIUnitFactor() / scale)
		leftEdge:SetWidth(px)
		rightEdge:SetWidth(px)
		bottomEdge:SetHeight(px)
		topLeft:SetHeight(px)
		topRight:SetHeight(px)
	end
	EdgeThickness()
	panel:HookScript("OnShow", EdgeThickness)
	local function PaintTab(tab, on)
		if pills then
			-- (One height for all, inside the bar: the picked one a warm fill, one under the mouse a shade
			-- lighter, the rest clear on the bar's ground.)
			tab:SetHeight(SEG_H)
			tab:SetFrameLevel(segBar:GetFrameLevel() + 1)
			local over = tab:IsMouseOver() and not on
			ns.RoundBox(tab, on and SEG_FILL or over and C.HOVER or CLEAR, on and SEG_EDGE or CLEAR, 8)
			local r, g, b = C.SOFT[1], C.SOFT[2], C.SOFT[3]
			if on or over then r, g, b = C.GOLD[1], C.GOLD[2], C.GOLD[3] end
			if over and not on then r, g, b = 1, 1, 1 end
			if tab.IsOff and tab.IsOff() then r, g, b = 0.45, 0.45, 0.45 end
			tab.label:SetTextColor(r, g, b)
			tab.label:SetVertexColor(r, g, b)
			if tab.icon then tab.icon:SetVertexColor(r, g, b) end
			if tab.dot then tab.dot:SetShown(tab.dotOn or false) end -- (worked out by Dots: a hover only paints)
			return
		end
		tab:SetHeight(on and TAB_H + 4 or TAB_H)
		tab.bg:SetColorTexture(unpack(on and PANEL_BG or TAB_BG))
		for _, side in ipairs({ tab.left, tab.right, tab.top }) do
			side:SetColorTexture(unpack(on and EDGE or DIM_EDGE))
		end
		if on then tab.top:SetColorTexture(1, 0.82, 0, 1) end
		tab.top:SetHeight(on and 2 or 1)
		-- (The picked tab drawn as a rounded card, gold round it, 2026-12-16: the round art's
		-- bottom is cut off by a clipping frame, so only the top corners show; its flat
		-- lines and ground are hidden meanwhile. Made when first picked, switched only on a
		-- change of state: a hover repaint touches none of it.)
		-- (ns.RoundBox is Style's: with Style left out (Modules.lua) the picked tab stays the
		-- flat one, its lines and ground shown, no card and no switch inside it.)
		local round = ns.RoundBox ~= nil
		if tab.lit ~= on then
			tab.lit = on
			local flat = not (on and round)
			tab.bg:SetShown(flat)
			tab.left:SetShown(flat)
			tab.right:SetShown(flat)
			tab.top:SetShown(flat)
			if on and round then
				if not tab.clip then
					local clip = CreateFrame("Frame", nil, tab)
					clip:SetAllPoints()
					clip:SetClipsChildren(true)
					clip:SetFrameLevel(math.max(0, tab:GetFrameLevel() - 1))
					local shape = CreateFrame("Frame", nil, clip)
					shape:SetPoint("TOPLEFT")
					shape:SetPoint("TOPRIGHT")
					shape:SetHeight(TAB_H + 24)
					tab.clip, tab.shape = clip, shape
				end
				ns.RoundBox(tab.shape, PANEL_BG, { 1, 0.82, 0, 0.9 }, 6)
				tab.clip:Show()
			elseif tab.clip then
				tab.clip:Hide()
			end
		end
		-- (A tab with a switch of its own (tab.IsOff): the switch inside it while picked, the
		-- name moved left of it. Made when first needed; a click on it is the right-click's.)
		local wantSwitch = on and round and tab.IsOff and true or false
		if wantSwitch and not tab.switch then
			local sw = CreateFrame("Button", nil, tab)
			sw:SetSize(28, 14)
			sw:SetPoint("RIGHT", -7, 0)
			sw.knob = sw:CreateTexture(nil, "OVERLAY")
			sw.knob:SetTexture(ns.TEXTURES .. "SmallDot")
			sw.knob:SetSize(10, 10)
			sw:SetScript("OnClick", function() tab.Flip(tab) end)
			sw:SetScript("OnEnter", function()
				local f = tab:GetScript("OnEnter")
				if f then f(tab) end
				-- (A switch held off by one above it: says which and that a click goes there. Tabs
				-- given their switch later (ns.TabContainer) have no tip line of their own for it.)
				local held = tab.switchKey and ns.HeldMasterKey(tab.switchKey)
				if held and ns.HeldSwitchLine and not tab.heldTipDone then
					if not GameTooltip:IsOwned(tab) then
						GameTooltip:SetOwner(tab, "ANCHOR_RIGHT")
					end
					GameTooltip:AddLine(ns.HeldSwitchLine(tab.switchKey) .. " " .. L["Click its switch to go there."], 1, 0.4, 0.4, true)
					GameTooltip:Show()
				end
			end)
			sw:SetScript("OnLeave", function() GameTooltip:Hide() end)
			tab.switch = sw
		end
		if tab.switch then
			tab.switch:SetShown(wantSwitch)
			if wantSwitch then
				local isOn = not tab.IsOff()
				if tab.switchOn ~= isOn then
					tab.switchOn = isOn
					ns.RoundBox(tab.switch, isOn and { 0.18, 0.48, 0.24 } or { 0.23, 0.21, 0.17 },
						isOn and { 0.31, 0.68, 0.38 } or { 0.35, 0.31, 0.25 }, 5)
					tab.switch.knob:ClearAllPoints()
					tab.switch.knob:SetPoint(isOn and "RIGHT" or "LEFT", isOn and -2 or 2, 0)
					tab.switch.knob:SetVertexColor(isOn and 0.92 or 0.6, isOn and 0.97 or 0.56, isOn and 0.91 or 0.47)
				end
			end
		end
		if tab.labelLeft ~= wantSwitch then
			tab.labelLeft = wantSwitch
			tab.label:ClearAllPoints()
			if wantSwitch then tab.label:SetPoint("LEFT", 10, 1) else tab.label:SetPoint("CENTER", tab.warnShift or 0, 1) end
		end
		local r, g, b = 1, 0.82, 0
		if on then r, g, b = 1, 1, 1 end
		-- (Its feature off (each.off / each.flip): its name greyed, so it reads as off.)
		if tab.IsOff and tab.IsOff() then r, g, b = 0.5, 0.5, 0.5 end
		tab.label:SetTextColor(r, g, b)
		tab.label:SetVertexColor(r, g, b) -- (one on Forever)
	end
	local tabs = {}
	for i, each in ipairs(list) do
		local tab = CreateFrame("Button", nil, parent)
		tab.label = tab:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		tab.label:SetPoint("CENTER", 0, 1)
		-- (The button's own fonts: with none, it took the label's font object
		-- away and left the Latin file, so Cinematic in Russian on an English
		-- client showed every tab as boxes. /cine debug cyrillic, run q6f1a.)
		tab:SetNormalFontObject("GameFontNormalSmall")
		tab:SetHighlightFontObject("GameFontNormalSmall")
		tab:SetDisabledFontObject("GameFontNormalSmall")
		tab:SetFontString(tab.label)
		tab:SetText(each[1])
		tab:SetSize(width or math.max(40, math.ceil(tab.label:GetStringWidth()) + 12), TAB_H)
		if pills then
			-- (Its icon left of its name, the two centered together; its dot after the name.)
			if each.icon then
				tab.icon = tab:CreateTexture(nil, "ARTWORK")
				tab.icon:SetTexture(each.icon)
				tab.icon:SetSize(14, 14)
				tab.icon:SetPoint("RIGHT", tab.label, "LEFT", -6, 0)
				tab.label:ClearAllPoints()
				tab.label:SetPoint("CENTER", 10, 0)
			end
			if each.changed then
				tab.Changed = each.changed
				tab.dot = tab:CreateTexture(nil, "OVERLAY")
				-- (SmallDot: a 16 px smooth disc. The 128 px ActionRoundMask shrunk to 6 px, 21 times down
				-- with no mipmaps, came out jagged: 2026-12-17.)
				tab.dot:SetTexture(ns.TEXTURES .. "SmallDot")
				tab.dot:SetVertexColor(C.GOLD[1], C.GOLD[2], C.GOLD[3])
				tab.dot:SetSize(6, 6)
				tab.dot:SetPoint("LEFT", tab.label, "RIGHT", 5, 0)
				tab.dot:Hide()
			end
		end
		if not pills then
		tab.bg = tab:CreateTexture(nil, "BACKGROUND")
		tab.bg:SetAllPoints()
		tab.left, tab.right, tab.top = Line(tab, EDGE), Line(tab, EDGE), Line(tab, EDGE)
		tab.left:SetPoint("TOPLEFT")
		tab.left:SetPoint("BOTTOMLEFT")
		tab.left:SetWidth(1)
		tab.right:SetPoint("TOPRIGHT")
		tab.right:SetPoint("BOTTOMRIGHT")
		tab.right:SetWidth(1)
		tab.top:SetPoint("TOPLEFT")
		tab.top:SetPoint("TOPRIGHT")
		local hover = tab:CreateTexture(nil, "HIGHLIGHT")
		hover:SetAllPoints()
		hover:SetColorTexture(1, 1, 1, 0.06)
		end
		-- (each.title: the full name when the tab shows a short one, Shoulder Cam's "Sway", first in its tip.)
		if each[2] then Tooltip(tab, each.title and (each.title .. ": " .. each[2]) or each[2]) end
		-- (each.flip: the tick (its key) that turns the tab's feature on and
		-- off, flipped by a right-click; each.off(): whether it's off, for one
		-- flipped by onRightClick. Off, its name greyed and its tip says so.
		-- 2026-11-17.)
		local flip = each.flip
		tab.switchKey = each.switchKey or flip -- (the key its switch flips: ns.TabContainer's, SetFlip, or the HUD section's)
		if flip then
			tab.IsOff = function() return not KeyGet(flip) end
		elseif each.off then
			tab.IsOff = each.off
		end
		-- (A tab's container switch given later, its frame made after the tabs:
		-- ns.TabContainer, 2026-11-17. Right-click flips it, off greys its name.)
		function tab.SetFlip(self, key)
			self.flipKey = key
			self.switchKey = key
			self.canFlip = true
			self.IsOff = function() return not KeyGet(key) end
			self:RegisterForClicks("LeftButtonUp", "RightButtonUp")
			-- (Picked: its switch needs room, laid out again. Not picked: painted as it was.)
			if tabs.picked and tabs.picked == self.shotIndex and tabs.relayout then
				tabs.relayout()
			else
				PaintTab(self, tabs.picked == self.shotIndex)
			end
		end
		if tab.IsOff and not each.quietOff then
			tab.heldTipDone = true -- (its own OffLine says it, the switch inside need not)
			local function OffLine(self)
				if not GameTooltip:IsOwned(self) then
					GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
					GameTooltip:SetText(each[1], 1, 0.82, 0)
				end
				if tab.switchKey and ns.HeldMasterKey(tab.switchKey) then
					GameTooltip:AddLine(ns.HeldSwitchLine(tab.switchKey) .. " " .. L["Click its switch to go there."], 1, 0.4, 0.4, true)
				elseif tab.IsOff() then
					GameTooltip:AddLine(L["Off. Right-click to turn it on."], 1, 0.4, 0.4, true)
				else
					GameTooltip:AddLine(L["Right-click to turn it off."], 0.6, 0.6, 0.6, true)
				end
				GameTooltip:Show()
			end
			if each[2] then
				tab:HookScript("OnEnter", OffLine)
			else
				tab:SetScript("OnEnter", OffLine)
				tab:SetScript("OnLeave", function() GameTooltip:Hide() end)
			end
		end
		-- (onRightClick(i): a right-click on a tab, its tip shown again after)
		if onRightClick or flip then tab:RegisterForClicks("LeftButtonUp", "RightButtonUp") end
		tab.canFlip = (onRightClick or flip) and true or nil -- (/cine debug sweep: every tab must, user rule)
		-- (The right-click's flip, also the switch inside the picked tab's click.)
		function tab.Flip(self)
			-- (Held off by a switch above it, its box greyed: a click goes to that switch.)
			local held = self.switchKey and ns.HeldMasterKey(self.switchKey)
			if held then
				ns.FindSetting(held, true)
				return
			end
			if self.flipKey then ns.FlipSettingKey(self.flipKey)
			elseif onRightClick then onRightClick(i) else ns.FlipSettingKey(flip) end
			PaintTab(self, tabs.picked == i)
			if GameTooltip:IsOwned(self) and self:GetScript("OnEnter") then self:GetScript("OnEnter")(self) end
		end
		tab:SetScript("OnClick", function(self, button)
			if button ~= "RightButton" then
				if ns.PadRescan then ns.PadRescan() end -- (the cursor's list, Skin.lua)
				return onClick(i)
			end
			self:Flip()
		end)
		tabs[i] = tab
		tab.shotSet, tab.shotIndex = tabs, i -- (PageShots.lua clicks through them)
		-- (The button puts its font object, and that object's gold, back as the
		-- mouse comes and goes: the tab's own color again after. A few calls a
		-- hover.)
		local function Repaint(self) PaintTab(self, tabs.picked == i) end
		tab:HookScript("OnEnter", Repaint)
		tab:HookScript("OnLeave", Repaint)
	end
	-- (Tabs that can be off: greyed or not again as settings change.)
	for _, tab in ipairs(tabs) do
		if tab.IsOff then
			controls[#controls + 1] = { debugName = "folder tabs off", owner = parent, Refresh = function()
				for i, each in ipairs(tabs) do
					if each.IsOff and tabs.picked then PaintTab(each, tabs.picked == i) end
				end
			end }
			break
		end
	end
	-- The rows of the tabs shown (a caller can hide some), as many on each as
	-- fit (tab.row: its row's number).
	local rows
	local function Rows()
		-- (Look D's bar: one row, each tab an equal share of the bar's width (the page's, less its margins),
		-- at least its words and icon wide. Measured again each time it's laid out.)
		if segBar then
			local shown, need = 0, 0
			for _, tab in ipairs(tabs) do
				if tab:IsShown() then
					shown = shown + 1
					need = math.max(need, math.ceil(tab.label:GetStringWidth()) + (tab.icon and 20 or 0) + (tab.dot and 11 or 0) + 16)
				end
			end
			local room = (parent:GetWidth() or 0) - 16
			local each = shown > 0 and math.floor((room - 2 * SEG_PAD - (shown - 1) * 2) / shown) or 0
			-- (Too narrow for every name (a small window, a long language): the icons alone, centered, each name
			-- on its tip. Never cut, never past the bar.)
			local iconsOnly = room > 0 and each < need and list.allIcons or false
			if not iconsOnly then each = math.max(each, need) end
			-- (list.segWide: a small bar, each tab that wide, centered: Roll Vision's.)
			if list.segWide then each = math.max(list.segWide, need) end
			rows = { {} }
			for _, tab in ipairs(tabs) do
				if tab:IsShown() then
					tab.label:SetAlpha(iconsOnly and 0 or 1)
					if tab.icon then
						tab.icon:ClearAllPoints()
						if iconsOnly then
							tab.icon:SetPoint("CENTER", -2, 0)
						else
							tab.icon:SetPoint("RIGHT", tab.label, "LEFT", -6, 0)
						end
					end
					if tab.dot then
						tab.dot:ClearAllPoints()
						if iconsOnly then
							tab.dot:SetPoint("LEFT", tab.icon, "RIGHT", 4, 0)
						else
							tab.dot:SetPoint("LEFT", tab.label, "RIGHT", 5, 0)
						end
					end
					tab:SetWidth(each)
					tab.row = 1
					rows[1][#rows[1] + 1] = tab
				end
			end
			return
		end
		-- (Fitted to their text: measured again each time, and when they'd
		-- run past maxWidth their padding shrinks first, so they keep to one
		-- row while the words fit.)
		if not width then
			local shown, textWidth = 0, 0
			for _, tab in ipairs(tabs) do
				if tab:IsShown() then
					tab.textWidth = math.ceil(tab.label:GetStringWidth())
					shown, textWidth = shown + 1, textWidth + tab.textWidth
				end
			end
			local pad = pills and 24 or 12
			if maxWidth and shown > 0 then
				local room = maxWidth - 8 - (shown - 1) * TAB_GAP - textWidth
				pad = math.max(4, math.min(pills and 24 or 12, math.floor(room / shown)))
			end
			for _, tab in ipairs(tabs) do
				if tab:IsShown() then
					-- (The picked tab with a switch of its own: 40 more, the switch's room.)
					local extra = (not pills and tab.IsOff and tabs.picked == tab.shotIndex) and 40 or 0
					local wide = (pad < (pills and 24 or 12) and tab.textWidth + pad or math.max(40, tab.textWidth + pad)) + extra
						+ (tab.warnExtra or 0) -- (room for its "!", set by the page's TabWarning: a refresh never narrows the picked tab under its switch)
					-- (A squeezed row (padding at its least) still leaves the switch 4 clear of the name: 10 in, the name,
					-- 4, the switch's 28, 7 out.)
					if extra > 0 then wide = math.max(wide, tab.textWidth + 49 + (tab.warnExtra or 0)) end
					tab:SetWidth(wide)
				end
			end
		end
		-- (Tabs of one width: the picked one with a switch of its own gets its room too.)
		if width and not pills then
			for _, tab in ipairs(tabs) do
				if tab:IsShown() then
					tab:SetWidth(width + ((tab.IsOff and tabs.picked == tab.shotIndex) and 40 or 0))
				end
			end
		end
		local x = 0
		rows = { {} }
		for _, tab in ipairs(tabs) do
			if tab:IsShown() then
				local w = tab:GetWidth()
				if maxWidth and x > 0 and x + w > maxWidth then
					rows[#rows + 1] = {}
					x = 0
				end
				local row = rows[#rows]
				row[#row + 1] = tab
				tab.row = #rows
				x = x + w + TAB_GAP
			end
		end
	end
	local base = CreateFrame("Frame", nil, parent)
	base:SetSize(1, 1)
	local function Show(picked)
		tabs.picked = picked
		if ns.FavoriteStarsPaint then ns.FavoriteStarsPaint() end -- (Favorites.lua: where you are changed)
		for i, each in ipairs(list) do
			if each.gone then tabs[i]:SetShown(not each.gone()) end
			if each.rename then tabs[i]:SetText(each.rename()) end
		end
		Rows()
		if segBar then
			-- (Look D's bar: the tabs in a row inside its ground, from the base's top left.)
			local left = 8
			if list.segWide then
				local wide = 2 * SEG_PAD - 2
				for _, tab in ipairs(rows[1]) do wide = wide + tab:GetWidth() + 2 end
				left = math.max(8, math.floor(((parent:GetWidth() or 0) - 16 - wide) / 2))
			end
			local x = left + SEG_PAD
			for _, tab in ipairs(rows[1]) do
				tab:ClearAllPoints()
				tab:SetPoint("BOTTOMLEFT", base, "TOPLEFT", x, SEG_PAD)
				x = x + tab:GetWidth() + 2
			end
			segBar:ClearAllPoints()
			segBar:SetPoint("BOTTOMLEFT", base, "TOPLEFT", left, 0)
			segBar:SetSize(math.max(1, x - 2 + SEG_PAD - left), SEG_H + 2 * SEG_PAD)
			tabs.height = SEG_H + 2 * SEG_PAD
			if tabs.Repaint then tabs.Repaint() else
				for i, tab in ipairs(tabs) do PaintTab(tab, i == picked) end
			end
			topLeft:Hide()
			topRight:Hide()
			return
		end
		tabs.height = #rows * (TAB_H + 4) -- (how high they reach now: their rows can change as they're measured again)
		-- (The picked one's row at the bottom, the rest above it in order.
		-- Each row up clears the picked tab's extra height.)
		-- (The picked tab's row as measured now: one hidden keeps an old row
		-- that may not be there any more, the HUD page's at Party after Raid Style.)
		local pickedRow = tabs[picked].row
		if not rows[pickedRow] then pickedRow = 1 end
		local order = { pickedRow }
		for r = 1, #rows do
			if r ~= pickedRow then order[#order + 1] = r end
		end
		for up, r in ipairs(order) do
			for n, tab in ipairs(rows[r]) do
				tab:ClearAllPoints()
				if n == 1 then
					tab:SetPoint("BOTTOMLEFT", base, "TOPLEFT", 8, (up - 1) * (TAB_H + 4))
				else
					tab:SetPoint("BOTTOMLEFT", rows[r][n - 1], "BOTTOMRIGHT", TAB_GAP, 0)
				end
			end
		end
		for i, tab in ipairs(tabs) do
			PaintTab(tab, i == picked)
			if i == picked then
				topLeft:ClearAllPoints()
				topLeft:SetPoint("TOPLEFT", panel, "TOPLEFT")
				topLeft:SetPoint("TOPRIGHT", tab, "BOTTOMLEFT", 1, 0)
				topRight:ClearAllPoints()
				topRight:SetPoint("TOPLEFT", tab, "BOTTOMRIGHT", -1, 0)
				topRight:SetPoint("TOPRIGHT", panel, "TOPRIGHT")
			end
		end
		-- (The picked tab hidden, its page picked some other way (the HUD's
		-- sections, by their hub icons): the top edge whole, no gap for it.)
		local open = tabs[picked]:IsShown()
		if not open then
			topLeft:ClearAllPoints()
			topLeft:SetPoint("TOPLEFT", panel, "TOPLEFT")
			topLeft:SetPoint("TOPRIGHT", panel, "TOPRIGHT")
		end
		topRight:SetShown(open)
	end
	Show(1)
	tabs.relayout = function() if tabs.picked then Show(tabs.picked) end end
	if segBar then
		-- (Laid out again as the page's width changes: made before it has one. A repaint for its dots,
		-- tabs.Repaint, called on a change: StylePages.lua.)
		parent:HookScript("OnSizeChanged", function() if tabs.picked then Show(tabs.picked) end end)
		function tabs.Repaint()
			for i, tab in ipairs(tabs) do
				if tab.Changed then
					local ok, mine = pcall(tab.Changed)
					tab.dotOn = ok and mine and true or false
				end
				PaintTab(tab, i == tabs.picked)
			end
		end
		-- (Its dots asked again each time the page shows: a change made on another page.)
		segBar:SetScript("OnShow", function() if tabs.picked then tabs.Repaint() end end)
		tabs.segBar = segBar -- (the tests and the Menu Lab read it)
	end
	-- (Every row of tabs, its lit one (tabs.picked) and what a click on one
	-- does: a favorite keeps the tab open in each row shown and clicks them
	-- open again, Favorites.lua.)
	ns.tabRows = ns.tabRows or {}
	local labels = {}
	for i, each in ipairs(list) do labels[i] = tostring(each[1]) end
	ns.tabRows[#ns.tabRows + 1] = { tabs = tabs, click = onClick, parent = parent, labels = labels }
	return panel, tabs, Show, base, #rows * (TAB_H + 4)
end

-- The Name Style page: how names look on nameplates showing just the name
-- (CineMode), with a preview of them at the top. PlateParts draws them. A
-- Style page (Interface > Nameplates band), none with Style left out; the
-- Names icon's own tab 2026-12-06 to 12-10, a Style page again since (the user).
-- The Style hub's Nameplates page (Nameplate Style): how the Nameplates page's Target
-- Indicator row looks (PlateParts draws it), a grid with a row for each kind
-- of unit it marks (your target, your target while it's after you, your
-- focus, the one under the mouse): whether it shows, its mark, color, which
-- of the unit's own parts take the color, size and movement. A preview of
-- each on a plate at the top; under the grid, the height of marks over the plate.
-- (In a block: the main chunk's locals are near Lua's cap.)
local CreateTargetArrowPanel
do
	-- The grid's rows: kind, label, tip. Aggro goes by your target's size
	-- and movement (no cells of its own for them), and by its style, color
	-- and Also color where they say Your target's.
	local MARK_KINDS = {
		{ "aggro", L["Aggro on you"], L["Any enemy attacking you."] },
		{ "target", L["Target"], L["Your target."] },
		{ "focus", L["Focus"], L["Your focus."] },
		{ "mouseover", L["Mouseover"], L["The unit under your mouse."] },
		{ "others", L["Default"], L["Every plate that no row above fits."] },
	}
	-- (- first: no mark.)
	local MARK_STYLES = {
		{ value = "none", text = "-" },
		{ value = "arrow", text = L["Arrow"] },
		{ value = "chevron", text = L["Chevron"] },
		{ value = "diamond", text = L["Diamond"] },
		{ value = "glow", text = L["Glow"] },
		{ value = "brackets", text = L["Brackets"] },
		{ value = "carets", text = L["Carets"] },
		{ value = "corners", text = L["Corners"] },
		{ value = "underline", text = L["Underline"] },
	}
	-- (The unit under the mouse: just the marks over its plate. Round it or
	-- under it, they hang in the air where its plate is hidden.)
	local MOUSEOVER_STYLES = {
		{ value = "none", text = "-" },
		{ value = "arrow", text = L["Arrow"] },
		{ value = "chevron", text = L["Chevron"] },
		{ value = "diamond", text = L["Diamond"] },
	}
	-- (Aggro: -, then Your target's, then the rest.)
	local AGGRO_STYLES = { MARK_STYLES[1], { value = "same", text = L["Your target's"] } }
	for i = 2, #MARK_STYLES do AGGRO_STYLES[#AGGRO_STYLES + 1] = MARK_STYLES[i] end
	-- (Default's: its - is the game's own look, no mark.)
	local OTHERS_STYLES = { { value = "none", text = L["The game's"] } }
	for i = 2, #MARK_STYLES do OTHERS_STYLES[#OTHERS_STYLES + 1] = MARK_STYLES[i] end
	local MARK_COLORS = {
		{ value = "gold", text = L["Gold"] },
		{ value = "reaction", text = L["By reaction"] },
		{ value = "class", text = L["Class colors"] },
		{ value = "custom", text = L["Custom"] },
	}
	local AGGRO_COLORS = { { value = "same", text = L["Your target's"] } }
	for _, choice in ipairs(MARK_COLORS) do AGGRO_COLORS[#AGGRO_COLORS + 1] = choice end
	-- (A plate's: - none, the next row's; the game's; the mark's; then as the mark's.)
	local PLATE_COLORS = { { value = "-", text = "-" }, { value = "game", text = L["The game's"] },
		{ value = "same", text = L["Mark's"] } }
	for _, choice in ipairs(MARK_COLORS) do PLATE_COLORS[#PLATE_COLORS + 1] = choice end
	-- The setting for a kind's cell (see Core's DEFAULTS).
	local function MarkKey(kind, key)
		return kind == "target" and "targetArrow" .. key or kind .. "Mark" .. key
	end
	-- A row's line: where its parts start, from its left, and its size; its
	-- drawer under it, in from the left, a line each (Row, Name, Mark, Color,
	-- Plate, When; Default's own no Row: it's always there).
	-- (Name first, then a column each: Mark (its preview), Plate (its
	-- chips: opacity, colors, size) and When (its chip), each a heading over
	-- the grid, in the color its drawer line's name has (COLUMN_COLORS).)
	local SHOW_X, NAME_X, PREVIEW_X, PLATE_X, WHEN_X = 16, 44, 232, 290, 414
	local ROW_W, NAME_W, PLATE_W, WHEN_W, NUMBER_W = 590, 186, 118, 128, 30 -- (When: up to the copy button)
	-- (The mock, 2026-11-25: the column names one dim grey, not three colors.)
	local COLUMN_COLORS = { Mark = { 0.6, 0.58, 0.54 }, Plate = { 0.6, 0.58, 0.54 }, When = { 0.6, 0.58, 0.54 } }
	local DRAWER_X, LINE_H, LABEL_W = 44, 34, 48
	-- The Also color column's parts: setting (<kind>Color<part>), name, tip,
	-- and (targetOnly) whether only your target's plate has one: the game's
	-- border, round your target's health bar alone.
	local ALSO_PARTS = {
		{ "Name", L["Name"], L["The unit's name in its mark's color, on its plate or shown alone."] },
		{ "Bar", L["Health bar"], L["The unit's health bar in its mark's color."] },
		{ "Border", L["Border"], L["The border the game puts around your target's health bar, in its mark's " ..
			"color."], targetOnly = true },
	}
	local ALSO_SHORT = { Name = L["Name"], Bar = L["Bar"], Border = L["Border"] }
	local ROW_H = 28
	function CreateTargetArrowPanel()
		local canvas, content = CreateScrollPage()

		local title = Label(content, "GameFontNormalLarge", L["Nameplate Style"])
		-- (The Nameplates icon's Plate Style tab, 2026-11-16: its tabs over the title.)
		local plateTabs, ShowPlateTab = ns.PageTabs(content, ns.ShowInTabs("plates"), ns.ShowInIndex("plates", "Nameplate Style"))
		title:SetPoint("TOPLEFT", plateTabs, "BOTTOMLEFT", 8, -14)
		-- (Two parts, each the Nameplates icon's tab (2026-11-16): Plate Style
		-- (Show in, the theme) and Marks (its rows, a page of their own in all
		-- but name); the preview shown with both. ShowPart: made with the body.)
		local ShowPart
		local subtitle = PageIntro(content, title,
			L["Makes your target, focus and mouseover stand out on the nameplates."])
		-- (Each tab its own intro, 2026-11-25: Smart's showed on Default too. ShowPart sets it.)
		local INTROS = { L["How every nameplate looks: its bar, its name and its parts."],
			L["Makes your target, focus and mouseover stand out on the nameplates."] }
		local introHelp = content.pageHelp
		-- (A warning triangle past the "?": friendly plates are the game's in
		-- dungeons and raids, as on the Nameplates page's Dungeons & raids tab.)
		PageIntro(content, content.pageHelp or title,
			L["Friendly plates in dungeons and raids"] .. "\n\n" ..
			L["In dungeons and raids, this page can't change friendly nameplates."], nil, true)

		local preview -- (below: drawn again as each setting changes)
		local function Changed()
			if ns.RefreshTargetArrows then ns.RefreshTargetArrows() end
			if preview then preview:Refresh() end
		end
		-- (Its switches, 2026-11-17, as its icon's tabs are laid out: Default's,
		-- the icon's (the plates' look; off, Smart and Cast Bars too), and
		-- Smart's own (its rows' marks and colors), under it. Each on a frame
		-- of its own too, for its tile's dot and right-click; the page's header
		-- switch is the shown part's: Pick.)
		local function SwitchChanged()
			Changed()
			if ns.RefreshPlateHealthStyle then ns.RefreshPlateHealthStyle() end
		end
		local switch = PageSwitch(content, "handlePlateStyle", L["Enable Page"],
			L["Turns the nameplates' look on or off, Smart, Cast Bars and Layout with it."], subtitle, SwitchChanged)
		local defaultSwitchFrame, smartSwitchFrame = CreateFrame("Frame", nil, content), CreateFrame("Frame", nil, content)
		for _, each in ipairs({ defaultSwitchFrame, smartSwitchFrame }) do
			each:SetSize(1, 1)
			each:SetPoint("TOPLEFT")
		end
		PageSwitch(defaultSwitchFrame, "handlePlateStyle", L["Enable Page"],
			L["Turns the nameplates' look on or off, Smart, Cast Bars and Layout with it."], defaultSwitchFrame, SwitchChanged)
		local smartCheck = PageSwitch(smartSwitchFrame, "plateMarks", L["Enable Page"],
			L["Turns Smart's marks and colors on or off."], smartSwitchFrame, SwitchChanged)
		-- (Everything below is made the first time the page is needed: lazyPages.)
		local function MakeBody()
			-- (What's on the page before the body: neither part's.)
			local before = {}
			for _, object in ipairs({ content:GetChildren() }) do before[object] = true end
			for _, object in ipairs({ content:GetRegions() }) do before[object] = true end
			local stack = Stack(switch, "check")
			-- (Its Show in row: on the Nameplates page's Style tab since 2026-11-25, the mock:
			-- the Style page shows only the look. An empty spot where its header was: the two
			-- parts below are placed from it, as they were from the header.)
			local showHeader = CreateFrame("Frame", nil, content)
			showHeader:SetSize(1, 1)
			showHeader.searchSkip = true
			stack:Add(showHeader, "label")

			-- The preview, as the Unit Frame Style page's: a scene of plates, one
			-- for each row of the grid (the first few, Default at the back), each
			-- drawn as this client's own plates are (its name over the bar,
			-- Forever's level box at the bar's right end) and dressed by its row:
			-- its mark, its name and health bar in their colors or its Also
			-- color's, the game's border round your target's bar, its opacity and
			-- size. The row being edited glows; a plate clicked opens its row.
			local previewed = "others"
			preview = CreateFrame("Frame", nil, content)
			-- (minHeight: the fitter (StylePages.lua) sizes a preview to the
			-- screen's shape, ~200 on an ultrawide: room kept for the game's plate
			-- with its debuffs over it and its lists under it.)
			local gameCapable = not ns.isRetail and ns.MakeGamePlate ~= nil
			preview:SetSize(560, 190)
			preview.minHeight = gameCapable and 210 or nil
			-- (Beside the settings, not over them (the mock, 2026-11-25: the first setting sat at
			-- the page's bottom edge): a fixed narrow stage, the editor on its right.)
			-- (Look C, 2026-12-11: the stage across the page over the settings, as the page is wide,
			-- the plate grown to 2.4 (maxScale below); 268 beside them before.)
			local lookC = ns.LOOK_C ~= nil
			preview.fixedWidth = not lookC and 268 or nil
			preview.minHeight = nil -- (its height: what shows on it, fixedHeight below)
			stack:Add(preview, "label")
			ns.StylePopout(preview, Tooltip) -- (StylePages.lua)
			if preview.SetClipsChildren then preview:SetClipsChildren(true) end
			local caption = preview:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
			caption:SetPoint("TOPLEFT", 6, -5)
			caption:SetText(L["Preview"])
			caption.searchSkip = true
			-- (Spots on the scene, as fractions of it, and a scale: the nearer
			-- ones first and larger; Default's at the back.)
			local SPOTS = { { 0.27, 0.42, 1 }, { 0.73, 0.40, 1 }, { 0.16, 0.76, 0.9 }, { 0.5, 0.70, 0.95 },
				{ 0.84, 0.76, 0.9 } }
			local BAR_W, BAR_H = 120, 10
			local WHO_COLORS = { Enemy = { 0.75, 0.1, 0.1 }, Neutral = { 0.85, 0.75, 0 }, Friendly = { 0, 0.6, 0.1 } }
			local GAME_FILL = "Interface\\TargetingFrame\\UI-StatusBar"
			local plates = {}
			-- (The game's own plate (PlateCopy.lua) where it can be built: the
			-- Look panel's previewer (PlateRowLook.lua), one big plate with its
			-- Unit and State lists, the user 2026-11-23 ("the same previewer in
			-- both"); it filled four plates before. The drawn plates stay for
			-- retail and a plate that can't be built.)
			local inner = gameCapable and ns.MakePlateRowLookPreview and ns.MakePlateRowLookPreview(preview, 268, "others", { oneList = true }) or nil
			if inner then
				inner:ClearAllPoints()
				inner:SetAllPoints(preview)
				inner.zoomSkip = true
				inner:Hide()
				-- (A state ticked: placed again by what it shows, debuffs or not.)
				inner.onStates = function() preview:Refresh() end
				-- (Look C: the plate as big as the wide stage lets it, and no Unit list: the stage shows
				-- the kind of unit whose Colors line you're on, Studio.lua's previewKind.)
				if lookC and ns.LookCStage then ns.LookCStage(preview, inner) end
				-- (Its own Scene pill: the pop-out's backdrop button would sit on its Unit list.)
				if preview.backButton then preview.backButton:Hide() end
				preview.backButton = nil
			end
			preview.lookPreview = inner -- (the test reads it: /cine debug platematch)
			if ns.SoftEdge then ns.SoftEdge(preview) end -- (a thin soft line round it, the user 2026-11-26)
			if inner then caption:Hide() end -- (the mock's stage: no caption over the plate)
			local function MakeSample(n)
				local plate = CreateFrame("Button", nil, preview)
				plate:SetSize(BAR_W + 40, 44)
				plate.bar = CreateFrame("Frame", nil, plate)
				plate.bar:SetSize(BAR_W, BAR_H)
				plate.bar:SetPoint("CENTER", plate, "CENTER", -8, -4)
				plate.bar:SetFrameLevel(plate:GetFrameLevel() + 2)
				local edge = plate.bar:CreateTexture(nil, "BORDER")
				edge:SetPoint("TOPLEFT", -1, 1)
				edge:SetPoint("BOTTOMRIGHT", 1, -1)
				edge:SetColorTexture(0, 0, 0, 1)
				plate.back = plate.bar:CreateTexture(nil, "ARTWORK", nil, -1)
				plate.back:SetAllPoints()
				plate.fill = plate.bar:CreateTexture(nil, "ARTWORK")
				plate.fill:SetPoint("TOPLEFT")
				plate.fill:SetPoint("BOTTOMLEFT")
				plate.fill:SetTexture(GAME_FILL)
				-- (The game's border round your target's bar: 2 pixels, just outside its black edge.)
				plate.border = {}
				for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
					local line = plate.bar:CreateTexture(nil, "BORDER", nil, 1)
					if side == "TOP" or side == "BOTTOM" then
						line:SetPoint(side .. "LEFT", edge, side .. "LEFT", -2, side == "TOP" and 2 or -2)
						line:SetPoint(side .. "RIGHT", edge, side .. "RIGHT", 2, side == "TOP" and 2 or -2)
						line:SetHeight(2)
					else
						line:SetPoint("TOP" .. side, edge, "TOP" .. side, side == "LEFT" and -2 or 2, 0)
						line:SetPoint("BOTTOM" .. side, edge, "BOTTOM" .. side, side == "LEFT" and -2 or 2, 0)
						line:SetWidth(2)
					end
					plate.border[#plate.border + 1] = line
				end
				-- (Forever's level, in a box of its own at the bar's right end; retail's plates have none.)
				if not ns.isRetail then
					plate.level = CreateFrame("Frame", nil, plate.bar)
					plate.level:SetSize(20, BAR_H + 4)
					plate.level:SetPoint("LEFT", plate.bar, "RIGHT", 4, 0)
					local levelEdge = plate.level:CreateTexture(nil, "BORDER")
					levelEdge:SetAllPoints()
					levelEdge:SetColorTexture(0.8, 0.65, 0.25, 1)
					local levelBack = plate.level:CreateTexture(nil, "ARTWORK")
					levelBack:SetPoint("TOPLEFT", 1, -1)
					levelBack:SetPoint("BOTTOMRIGHT", -1, 1)
					levelBack:SetColorTexture(0.05, 0.04, 0.03, 0.9)
					local levelText = plate.level:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
					levelText:SetPoint("CENTER", 0, 0)
					levelText:SetText(tostring(18 + n))
					levelText.searchSkip = true
				end
				plate.name = plate.bar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
				plate.name:SetPoint("BOTTOM", plate.bar, "TOP", 0, 3)
				plate.name.searchSkip = true
				-- (A cast under its bar, at the Cast Bar Style page's size and cast
				-- color, filling over and over: the spell's icon at its left.)
				plate.cast = CreateFrame("Frame", nil, plate.bar)
				plate.cast:SetPoint("TOP", plate.bar, "BOTTOM", 0, -3)
				local castEdge = plate.cast:CreateTexture(nil, "BACKGROUND")
				castEdge:SetPoint("TOPLEFT", -1, 1)
				castEdge:SetPoint("BOTTOMRIGHT", 1, -1)
				castEdge:SetColorTexture(0, 0, 0, 1)
				local castBack = plate.cast:CreateTexture(nil, "BORDER")
				castBack:SetAllPoints()
				castBack:SetColorTexture(0.2, 0.2, 0.2, 1)
				plate.castFill = plate.cast:CreateTexture(nil, "ARTWORK")
				plate.castFill:SetPoint("TOPLEFT")
				plate.castFill:SetPoint("BOTTOMLEFT")
				plate.castFill:SetTexture(GAME_FILL)
				local castIcon = plate.cast:CreateTexture(nil, "ARTWORK")
				castIcon:SetPoint("RIGHT", plate.cast, "LEFT", -2, 0)
				castIcon:SetTexture(({ "Interface\\Icons\\Spell_Fire_FlameBolt", "Interface\\Icons\\Spell_Frost_FrostBolt02",
					"Interface\\Icons\\Spell_Shadow_ShadowBolt", "Interface\\Icons\\Spell_Nature_Lightning",
					"Interface\\Icons\\Spell_Holy_FlashHeal", "Interface\\Icons\\Spell_Nature_Slow" })[(n - 1) % 6 + 1])
				castIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
				plate.castIcon = castIcon
				-- (The row being edited: a soft gold glow behind its plate.)
				plate.glow = plate:CreateTexture(nil, "BACKGROUND")
				plate.glow:SetPoint("TOPLEFT", plate.bar, "TOPLEFT", -10, 22)
				plate.glow:SetPoint("BOTTOMRIGHT", plate.bar, "BOTTOMRIGHT", plate.level and 34 or 10, -8)
				plate.glow:SetColorTexture(1, 0.82, 0, 0.12)
				-- (A row hovered in the grid: its plate lit brighter, see preview:Hover.)
				plate.lit = plate:CreateTexture(nil, "BACKGROUND", nil, 1)
				plate.lit:SetAllPoints(plate.glow)
				plate.lit:SetColorTexture(1, 1, 1, 0.14)
				plate.lit:Hide()
				plate:SetScript("OnClick", function(self)
					if self.kind and preview.OnPlateClick then preview.OnPlateClick(self.kind) end
					preview:Pick(self.kind)
				end)
				plate:SetScript("OnEnter", function(self)
					if not self.kind then return end
					GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
					GameTooltip:SetText(self.full or "", 1, 0.82, 0)
					GameTooltip:AddLine(L["Click to open its row."], 1, 1, 1, true)
					GameTooltip:Show()
				end)
				plate:SetScript("OnLeave", GameTooltip_Hide)
				plate.goal = { alpha = 1, width = 1, height = 1 }
				plate.now = { alpha = 1, width = 1, height = 1 }
				plate.phase = n * 1.7 -- (each plate's fight at its own point in the loop)
				plate.health = 1
				plates[n] = plate
				return plate
			end
			-- The rows shown: the first few on the grid, then Default.
			local function ShownRows()
				local list, others = {}, nil
				for _, id in ipairs(ns.TargetMarkOrder()) do
					if ns.MarkRowBase(id) == "others" then
						others = others or id
					elseif #list < #SPOTS then
						list[#list + 1] = id
					end
				end
				return list, others or "others"
			end
			-- Picks a row to preview (one taken off: back to Default).
			function preview:Pick(id)
				previewed = id or "others"
				self:Refresh()
				if self.OnPicked then self.OnPicked() end -- (the grid: its row lit)
			end
			-- A row hovered in the grid (nil: none): its plate lit, when it's on the scene.
			function preview:Hover(id)
				for _, plate in pairs(plates) do
					plate.lit:SetShown(id ~= nil and plate.kind == id and plate:IsShown())
				end
			end
			-- Dresses a plate as its row says. (Named as its row, so each is
			-- told apart at a glance.)
			-- (who: the plate's own kind of unit, its bar's color under the row's,
			-- 2026-11-16: Hostile, Neutral, Friendly or Player (your class's color),
			-- the plate named for it.)
			local WHO_PLATES = { { "Enemy", L["Hostile"] }, { "Neutral", L["Neutral"] }, { "Friendly", L["Friendly"] },
				{ "Player", L["Player"] } }
			local function Dress(plate, kind, who)
				plate.kind = kind
				local base, reaction = ns.MarkRowBase(kind)
				local info = preview.RowInfo and preview.RowInfo(kind)
				plate.full = info and info.full or L["Default"]
				plate.name:SetText(who and who[2] or info and info.label or L["Default"])
				plate.glow:Hide() -- (one plate shown now, 2026-11-16: no glow to tell the picked one apart)
				local shown = ns.TargetMarkSetting("Show", kind) and true or false
				plate.arrow = plate.arrow or ns.MakeTargetArrow(plate.bar, plate.bar)
				ns.StyleTargetArrow(plate.arrow, nil, kind)
				plate.arrow:SetShown(shown and ns.TargetMarkSetting("Style", kind) ~= "none")
				plate.arrow:SetAlpha(ns.TargetMarkSetting("Opacity", kind) or 1)
				local tintKind = ns.TargetMarkTintKind(kind)
				local r, g, b = ns.TargetPlateColour(nil, tintKind)
				if shown and ns.TargetMarkAlso("ColorName", tintKind) then
					plate.name:SetTextColor(r, g, b)
				else
					plate.name:SetTextColor(1, 1, 1) -- (the game's names over plates: white)
				end
				local colors = WHO_COLORS[(who and who[1]) or (reaction or ""):match("^%u%l+") or ""] or WHO_COLORS.Enemy
				if who and who[1] == "Player" then
					local class = select(2, UnitClass("player"))
					local classColor = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
					colors = classColor and { classColor.r, classColor.g, classColor.b } or { 0.25, 0.78, 0.92 }
				end
				local fr, fg, fb = colors[1], colors[2], colors[3]
				if shown and ns.TargetMarkAlso("ColorBar", tintKind) then fr, fg, fb = r, g, b end
				plate.fill:SetVertexColor(fr, fg, fb)
				plate.back:SetColorTexture(fr * 0.25, fg * 0.25, fb * 0.25, 1)
				-- (The border: your target's own, white unless its Also color takes it.)
				local targeted = base == "target" or base == "aggro"
				for _, line in ipairs(plate.border) do
					line:SetShown(targeted)
					if shown and ns.TargetMarkAlso("ColorBorder", tintKind) then
						line:SetColorTexture(r, g, b, 1)
					else
						line:SetColorTexture(1, 1, 1, 1)
					end
				end
				-- (Its row's Look: the bar's texture and border, the name's font,
				-- size, outline and shadow, the level box. PlateRowLook.lua.)
				local look = ns.PlateRowLookFor and ns.PlateRowLookFor(kind)
				-- (Where the row sets none: the plate theme's bar and border, as the
				-- plates have them, and the Look panel's preview; else the game's.
				-- 2026-11-16: the theme never showed here.)
				local themeTexture, themeEdge, themeSize, themeR, themeG, themeB
				if ns.PlateThemeBar then themeTexture, themeEdge, themeSize, themeR, themeG, themeB = ns.PlateThemeBar() end
				local texture = look and look.texture
				if texture == nil then texture = themeTexture end
				if texture and texture ~= "game" and ns.SetStyleTexture then
					ns.SetStyleTexture(plate.fill, texture)
				else
					plate.fill:SetTexture(GAME_FILL)
				end
				local border = look and look.border
				if not border and themeEdge then border = { themeEdge, themeSize, themeR, themeG, themeB } end
				if border and border[1] == "line" then
					plate.edges = plate.edges or ns.MakeStyleEdges(plate.bar)
					ns.DressStyleEdges(plate.edges, border[2], border[3], border[4], border[5], 1, true)
					plate.edges:Show()
				elseif plate.edges then
					plate.edges:Hide()
				end
				if plate.level then plate.level:SetShown(not (look and look.level == false)) end
				local nameFile, nameSize, nameFlags = _G.GameFontNormal:GetFont()
				if look and look.outline and look.outline >= 0 and ns.OutlinedFlags then
					nameFlags = ns.OutlinedFlags(nameFlags, look.outline)
				end
				if ns.SetPlateNameFont then
					ns.SetPlateNameFont(plate.name, _G.GameFontNormal, look and look.font or nameFile, nameSize,
						look and look.size or 1, nameFlags)
				end
				plate.name:SetShadowOffset(look and look.shadow == "none" and 0 or 1, look and look.shadow == "none" and 0 or -1)
				-- (The cast: the Cast Bar Style page's size, times the bar's, and its cast color.)
				local castLook = ns.PlateCastLook and ns.PlateCastLook()
				plate.castW = castLook and castLook.plateCastWidth or 1
				local castH = 6 * (castLook and castLook.plateCastHeight or 1)
				plate.cast:SetHeight(castH)
				plate.castIcon:SetSize(math.max(8, castH + 2), math.max(8, castH + 2))
				plate.castFill:SetVertexColor(castLook and castLook.plateCastR or 1, castLook and castLook.plateCastG or 0.7,
					castLook and castLook.plateCastB or 0)
				-- (Its opacity and health bar's size, the sizes this client takes
				-- (ns.plateSizes: Forever's the width); moved to by the OnUpdate below.)
				local goal, sizes, db = plate.goal, ns.plateSizes or {}, ns.GetDB()
				goal.alpha = shown and (ns.TargetMarkSetting("Alpha", kind) or 1) or 0.35
				goal.width = (shown and sizes.width and ns.TargetMarkSetting("PlateWidth", kind) or 1)
					* (sizes.width and db.plateStyleWidth or 1)
				goal.height = (shown and sizes.height and ns.TargetMarkSetting("PlateHeight", kind) or 1)
					* (sizes.height and db.plateStyleHeight or 1)
			end
			function preview:Refresh()
				if not (ns.MakeTargetArrow and ns.GetDB()) then return end
				ns.StyleScene(self, 0.55, 0.8) -- (the Style pages' scene: StylePages.lua)
				local list, others = ShownRows()
				local onScene = previewed == others
				for _, id in ipairs(list) do onScene = onScene or id == previewed end
				if not onScene then
					-- (A row further down the grid, picked: in the last spot.)
					local found = false
					for _, id in ipairs(ns.TargetMarkOrder()) do found = found or id == previewed end
					if found then list[math.min(#list + 1, #SPOTS)] = previewed else previewed = others end
				end
				local width, height = self:GetWidth(), self:GetHeight()
				local used = {}
				-- (Two plates side by side always inside it: a narrow preview (the
				-- small sticky one) draws them smaller, each kept off its edges.
				-- Before, the right-hand ones ran past it and were cut off: /cine
				-- debug sweep, 2026-11-17.)
				local plateW = (BAR_W * math.max(1, (plates[1] and plates[1].goal.width) or 1)) + 40 + 28
				local fit = math.min(1, (width - 12) / (2 * plateW + 8))
				local function Place(n, spot, kind, who)
					local plate = plates[n] or MakeSample(n)
					plate:ClearAllPoints()
					local scale = math.max(0.3, spot[3] * fit)
					plate:SetScale(scale)
					local half = plateW * scale / 2
					local x = math.max(half + 4, math.min(width - half - 4, width * spot[1]))
					plate:SetPoint("CENTER", self, "TOPLEFT", x / scale, -height * spot[2] / scale)
					plate:Show()
					Dress(plate, kind, who)
					used[n] = true
				end
				-- (The game's own plate where it can be built; else the drawn.)
				local gameMode = inner and inner.gamePlate and ns.GamePlateReady(inner.gamePlate) and true or false
				self.gameMode = gameMode
				if inner then inner:SetShown(gameMode) end
				caption:SetText(self.hoverTheme and L["Preview: not saved"] or L["Preview"])
				caption:SetShown(not gameMode) -- (the previewer has its own "not saved")
				if gameMode then
					-- (What it shows, cast bar to name (0 to NAME_TOP of the plate) or
					-- to its debuffs over the name (DEBUFF_TOP) when they're on, in the
					-- middle of the room over its lists (the user 2026-11-23: it sat
					-- low, the room over it empty; centered on the name, its debuffs
					-- filled the top). As big as fits with its debuffs. Centered on its
					-- bar, as the game's (the user: moved left for the crowd control
					-- icon, it looked off center); that icon, 180 right of the middle,
					-- kept inside.)
					-- (2026-11-25: your Layout on it, and fitted by what it measures, its
					-- debuffs kept over its name: PlateRowLook.lua's PlatePreviewFit. Fixed
					-- heights before, and no layout: the debuffs sat on the name.)
					self.noAutoFit = true
					inner.kind, inner.hoverTheme = previewed, self.hoverTheme
					-- (Look C: fitted to the tabs' one stage height, which stays put, as Cast Bars'.)
					inner.fitToHeight = ns.StylePreviewIsPopped and ns.StylePreviewIsPopped(self) or lookC or nil
					ns.PlatePreviewFit(inner, width, height, inner.plateLift or 38)
					-- (The stage as tall as what shows (the mock): the fitter sized again. Not while
					-- popped out: the window keeps its own height, the plate fitted to it.)
					-- (Not for a pixel: the measure differs by a hair between draws, and the stage
					-- went 132, 133, 132... as it was drawn, the plate shaking, run q85bc.)
					if not inner.fitToHeight and inner.fitHeight and math.abs(inner.fitHeight - (self.fixedHeight or 0)) > 1.5 then
						self.fixedHeight = inner.fitHeight
						if ns.FitStylePreview then C_Timer.After(0, function() ns.FitStylePreview(self) end) end
					end
					for _, plate in pairs(plates) do plate:Hide() end
					return
				end
				self.noAutoFit = nil
				-- (The row picked (Default to start) on four plates, one in each
				-- quarter of the scene, 2026-11-16: a hostile, a neutral, a friendly
				-- unit and a player.)
				for n, who in ipairs(WHO_PLATES) do
					local column, row = (n - 1) % 2, math.floor((n - 1) / 2)
					Place(n, { 0.25 + column * 0.5, 0.3 + row * 0.44, 0.95 }, previewed, who)
				end
				for n, plate in pairs(plates) do
					if not used[n] then plate:Hide() end
				end
			end
			-- Moving like plates in a fight: health dropping in hits and filling
			-- again, each plate at its own point, and its opacity and size going to
			-- its row's in the Change time (plateStyleFadeTime), as PlateParts'
			-- easer moves them. The marks bob on their own (StyleTargetArrow).
			local HEALTH_TIME = 9
			local started = GetTime()
			-- (The health for a time in the loop: full, five hits, a pause, filled again.)
			local function HealthAt(t)
				if t < 1.5 then return 1 end
				if t < 4.5 then return 1 - 0.13 * (math.floor((t - 1.5) / 0.6) + 1) end
				if t < 6 then return 0.35 end
				return math.min(1, 0.35 + (t - 6) / 2 * 0.65)
			end
			-- (Shown again: at their rows' look at once, as plates just come.)
			-- (Hooked: StylePopout's own OnShow fits it to the page's width.)
			preview:HookScript("OnShow", function(self)
				self.snap = true
				self:Refresh()
			end)
			preview:HookScript("OnSizeChanged", function(self)
				if self:IsShown() then self:Refresh() end
			end)
			preview.snap = true
			ns.SetOnUpdate(preview, function(self, elapsed)
				local time = ns.PlateChangeTime and ns.PlateChangeTime() or 1.5 -- (CineMode's Fading, 2026-11-25)
				local t = GetTime() - started
				for _, plate in pairs(plates) do
					if plate:IsShown() then
						for what, goal in pairs(plate.goal) do
							plate.now[what] = self.snap and goal or ns.Approach(plate.now[what], goal, elapsed, time)
						end
						plate:SetAlpha(plate.now.alpha)
						plate.bar:SetSize(BAR_W * plate.now.width, BAR_H * plate.now.height)
						plate.health = ns.Approach(plate.health, HealthAt((t + plate.phase) % HEALTH_TIME), elapsed, 0.25)
						plate.fill:SetWidth(math.max(0.01, plate.bar:GetWidth() * plate.health))
						-- (The cast filling over 2.5 of every 3 seconds, each plate at its own point.)
						local castWidth = plate.bar:GetWidth() * (plate.castW or 1)
						plate.cast:SetWidth(castWidth)
						plate.castFill:SetWidth(math.max(0.01, castWidth * math.min(1, (t + plate.phase) % 3 / 2.5)))
					end
				end
				self.snap = nil
			end)
			controls[#controls + 1] = preview

			-- A choice from a list: a dropdown, or on a client without the modern
			-- one a button that steps through them.
			local function Pick(parent, key, choices, width)
				RecordKey(content, key) -- (for Reset page: the row's own isn't the page)
				local pick = Dropdown(parent, key, choices, width, Changed)
				if pick then
					return pick
				end
				pick = ns.PanelButton(parent)
				pick:SetSize(width, 22)
				pick:SetScript("OnClick", function()
					local db = ns.GetDB()
					local now = 0
					for i, choice in ipairs(choices) do
						if db[key] == choice.value then now = i end
					end
					db[key] = choices[now % #choices + 1].value
					Refresh()
					Changed()
				end)
				pick.Refresh = function(self)
					for _, choice in ipairs(choices) do
						if ns.GetDB()[key] == choice.value then self:SetText(choice.text) end
					end
				end
				controls[#controls + 1] = pick
				RecordKey(content, key)
				return pick
			end

			-- The look (2026-11-25): the Style Studio's editor (Style/Studio/Frames/Nameplates.lua),
			-- the Default row's and each Smart row's Look as its variants, the plate theme as
			-- tiles (with the page's switch, as the rest: the list was exempt), Width, Height
			-- and Change time (from Smart's All rows). In place of the Theme list, its note and
			-- Customize (which clicked a hidden Smart button). Its variant and the preview's
			-- row are one pick: preview.OnPicked below.
			RecordKey(content, "plateTheme")
			if ns.PlateStudioVariants then ns.PlateStudioVariants() end
			content.plateEditor = ns.StyleEditorPage(ns.lowHealthKit, content, stack, "plates",
				{ preview = preview, canvas = canvas, side = not lookC, only = true, -- (Default's own: rows are on Smart)
					lookC = lookC or nil, width = lookC and 590 or nil })
			do
				local editor = content.plateEditor
				local pickEditor = editor.Pick
				function editor.Pick(self, partId, variant)
					if variant ~= nil and variant ~= self.variant and preview.Pick then
						self.variant = variant
						preview:Pick(variant) -- (its OnPicked: the grid's row lit)
					end
					return pickEditor(self, partId, variant)
				end
			end
			-- (The page drawn again after a change made in the Studio: the grid's chips and the preview.)
			ns.RefreshPlateStylePage = function()
				if canvas:IsVisible() then Refresh() end
			end

			-- The grid: a line for each row in the order a plate tries them, its
			-- mark's preview, name and what's set apart from the usual (chips);
			-- its settings in a drawer under it, opened by clicking the line.
			-- (What's made from here on: the Marks part; before it, Plate Style's.)
			local styleMade = {}
			for _, object in ipairs({ content:GetChildren() }) do styleMade[object] = true end
			for _, object in ipairs({ content:GetRegions() }) do styleMade[object] = true end
			local marksHeader = stack:Header(content, L["Smart Style"]) -- (Marks until 2026-11-16)
			local marksHelp = stack:Help(content, L["Each plate takes its look from the first row that fits it, top to bottom."])
			-- (Under the mock's chrome its title says Smart Style already: the header unseen,
			-- its words the title's tooltip, run q1a4c's shot.)
			if content.mockHead then
				marksHeader:SetAlpha(0)
				marksHeader:SetHeight(1)
				if marksHelp then marksHelp:Hide() end -- (its "?")
			end
			-- (The columns' headings: what a row sets on the mark, on the plate, and when.)
			local headings = CreateFrame("Frame", nil, content)
			headings:SetSize(ROW_W, 16)
			stack:Add(headings, "label")
			for _, column in ipairs({ { "Mark", L["Mark"], PREVIEW_X, L["The row's mark over the plate."] },
				{ "Plate", L["Look"], PLATE_X, L["What the row changes on the plate itself."] },
				{ "When", L["When"], WHEN_X, L["When the row applies."] } }) do
				local heading = CreateFrame("Frame", nil, headings)
				heading:SetSize(60, 16)
				heading:SetPoint("LEFT", headings, "LEFT", column[3], 0)
				local text = Label(heading, "GameFontNormalSmall", column[2])
				text:SetPoint("LEFT")
				text:SetTextColor(unpack(COLUMN_COLORS[column[1]]))
				text.searchSkip = true
				Tooltip(heading, column[4])
			end
			local grid = CreateFrame("Frame", nil, content)
			grid:SetSize(ROW_W, ROW_H * #MARK_KINDS)
			stack:Add(grid, "label")
			-- The kinds of row (Core's MARK_ROW_KINDS), in the Kind dropdown's
			-- order: id, name, tip.
			local KINDS = {
				{ "target", L["Target"], L["Your target."] },
				{ "softtarget", L["Soft target"], L["The enemy the game picks as you face it, before you target it."] },
				{ "focus", L["Focus"], L["Your focus."] },
				{ "mouseover", L["Mouseover"], MARK_KINDS[4][3] },
				{ "aggro", L["Aggro on you"], MARK_KINDS[1][3] },
				{ "aggroother", L["Aggro on not you"], L["Any enemy attacking someone friendly other than you."] },
				{ "aggrononank", L["Aggro on non-tank"], L["Any enemy attacking a player who isn't a tank."] },
				{ "aggrohealer", L["Aggro on a healer"], L["Any enemy attacking a healer."] },
				{ "tapped", L["Not your kill"], L["An NPC someone outside your group hit first, so you get no credit for it."] },
				{ "npc", L["Normal NPC"], L["Living NPCs that aren't elite, rare or a boss."] },
				{ "elite", L["Elite NPC"], L["Living elite, rare elite and boss NPCs."] },
				{ "npcs", L["NPC"], L["Any living NPC, normal or elite."] },
				{ "players", L["Players"], L["Players, friendly or enemy."] },
				{ "minions", L["Minions"], L["Anything a player controls: pets, totems and guardians."] },
				{ "all", L["Any unit"], L["Every plate: NPCs, players and minions."] },
				{ "others", L["Default"], MARK_KINDS[5][3] },
			}
			local KIND_INFO = {}
			for _, kind in ipairs(KINDS) do KIND_INFO[kind[1]] = kind end
			local REACTION_NAMES = { Enemy = L["Enemy"], Neutral = L["Neutral"], Friendly = L["Friendly"] }
			local REACTION_TIPS = { Enemy = L["Limits this row to the enemies among them."],
				Neutral = L["Limits this row to the neutral ones among them."],
				Friendly = L["Limits this row to the friendly ones among them."] }
			-- (A Who of one or more, "EnemyNeutral": Enemy/Neutral.)
			local function WhoName(reaction)
				local names = {}
				for who in reaction:gmatch("%u%l+") do names[#names + 1] = REACTION_NAMES[who] or who end
				return table.concat(names, "/")
			end
			-- (The Units rows' units, by Core's MARK_UNIT_FLAGS letters: their
			-- names, NPC for both ranks, Any unit for all; their tips.)
			local UNIT_LETTERS = { n = "npc", e = "elite", p = "players", m = "minions" }
			local function UnitsName(flags)
				if flags == "nepm" then return KIND_INFO.all[2] end
				local names = {}
				for letter in flags:gsub("ne", "N"):gmatch(".") do
					names[#names + 1] = letter == "N" and KIND_INFO.npcs[2] or KIND_INFO[UNIT_LETTERS[letter]][2]
				end
				return table.concat(names, ", ")
			end
			-- (An Aggro mix's: Aggro: and who (You, Not you) and their roles
			-- (Tank/Healer/DPS), each left out with all of it ticked.)
			local AGGRO_NAMES = { t = L["Tank"], h = L["Healer"], d = L["DPS"] }
			local function AggroName(flags)
				local parts = {}
				if not (flags:find("y", 1, true) and flags:find("o", 1, true)) then
					parts[1] = flags:find("y", 1, true) and L["You"] or L["Not you"]
				end
				local roles = {}
				for letter in flags:gsub("[yo]", ""):gmatch(".") do roles[#roles + 1] = AGGRO_NAMES[letter] end
				if #roles < 3 then parts[#parts + 1] = table.concat(roles, "/") end
				return L["Aggro"] .. ": " .. (#parts > 0 and table.concat(parts, ", ") or L["Anyone"])
			end
			local function UnitsTip(flags)
				local tips = {}
				for letter in flags:gmatch(".") do tips[#tips + 1] = KIND_INFO[UNIT_LETTERS[letter]][3] end
				return table.concat(tips, " ")
			end
			-- (A Distance's name in the Distance dropdown, short beside a row's
			-- name, and its tip.)
			local DISTANCE_NAMES = { In11 = L["Within 11 yards"], In28 = L["Within 28 yards"],
				In40 = L["Within 40 yards"], Past28 = L["Past 28 yards"], Past40 = L["Past 40 yards"],
				OutOfRange = L["Out of range"], NearAggro = L["Near aggro range"] }
			local DISTANCE_SHORT = { In11 = L["in 11 yd"], In28 = L["in 28 yd"], In40 = L["in 40 yd"],
				Past28 = L["past 28 yd"], Past40 = L["past 40 yd"], OutOfRange = L["out of range"],
				NearAggro = L["near aggro"] }
			-- (Near aggro range, its own tip: Frames' ns.UnitNearAggro.)
			local NEAR_AGGRO_TIP = L["Only hostile NPCs roughly close enough to attack you."]
			local DISTANCE_TIP = L["Only units roughly that far from you."]
			-- (Any yards, Core's In<N>y / Past<N>y, and the fixed In/Past ones
			-- not listed above: named from their yards.)
			local function DistanceName(distance)
				if DISTANCE_NAMES[distance] then return DISTANCE_NAMES[distance] end
				local side, yards = ns.MarkDistanceYards(distance)
				if not side then return nil end
				-- ("yd": "Within ~30 yards" was cut short in its dropdown, run q76d2.)
				if yards == 5 then return side == "In" and L["Within melee"] or L["Past melee"] end
				return (side == "In" and L["Within %d yd"] or L["Past %d yd"]):format(yards)
			end
			local function DistanceShort(distance)
				if DISTANCE_SHORT[distance] then return DISTANCE_SHORT[distance] end
				local side, yards = ns.MarkDistanceYards(distance)
				if not side then return nil end
				if yards == 5 then return side == "In" and L["in melee"] or L["past melee"] end
				return (side == "In" and L["in %d yd"] or L["past %d yd"]):format(yards)
			end
			-- A row's names and tip from its id: its kind's name (label), what's
			-- under it (sub: its Who, Distance and number), all in one line (full);
			-- a name of your own (markNames) for label and full instead, its own
			-- in auto and its tip.
			local AutoRowInfo
			local function RowInfo(id)
				local info = AutoRowInfo(id)
				local db = ns.GetDB() -- (nil while the page is first made, at load)
				-- (A default row's name too, Core's SMART_ROW_NAMES: "" a cleared one.)
				local own = ns.MarkRowOwnName(db, id)
				info.auto = info.full
				if own then
					info.label, info.sub, info.full = own, nil, own
					info.tip = "|cffffd100" .. info.auto .. "|r\n" .. info.tip
				end
				return info
			end
			function AutoRowInfo(id)
				local base, reaction, copy, distance = ns.MarkRowBase(id)
				local kind = KIND_INFO[base] or KINDS[1]
				if not KIND_INFO[base] and ns.MARK_UNIT_FLAGS[base] then
					kind = { base, UnitsName(ns.MARK_UNIT_FLAGS[base]), UnitsTip(ns.MARK_UNIT_FLAGS[base]) }
				elseif not KIND_INFO[base] and ns.MARK_AGGRO_FLAGS[base] then
					kind = { base, AggroName(ns.MARK_AGGRO_FLAGS[base]), L["Any enemy attacking whoever is ticked."] }
				end
				local who = reaction and WhoName(reaction)
				local far = distance and DistanceShort(distance)
				local number = copy and "(" .. copy .. ")"
				local scope = who and far and who .. ", " .. far or who or far
				local sub = scope and number and scope .. " " .. number or scope or number
				local fullScope = (who or "") .. (who and distance and ", " or "")
					.. (distance and DistanceName(distance) or "")
				return { id = id, base = base, reaction = reaction, distance = distance, label = kind[2], sub = sub,
					full = kind[2] .. (fullScope ~= "" and " - " .. fullScope or "") .. (number and " " .. number or ""),
					tip = kind[3] .. (reaction and " " .. (REACTION_TIPS[reaction]
						or (L["Limits this row to these among them: %s."]):format(WhoName(reaction))) or "")
						.. (distance and " " .. (distance == "NearAggro" and NEAR_AGGRO_TIP or DISTANCE_TIP) or "") }
			end
			preview.RowInfo = RowInfo
			ns.PlateRowLabel = function(id) return RowInfo(id).full end -- (the Studio's variants' names)

			-- When each row fits, in its drawer (as the Standard Frames page's rows:
			-- Always, the dropdowns, roles, a rule: Core's MARK_WHEN_WORDS).
			local WHEN_LAYOUT = { edit = true }
			local WHEN_GROUP = { combat = 1, calm = 1, nocombat = 1, camera = 1, enemy = 2, friendly = 2, near = 2,
				near28 = 2 }
			local WHEN_NAMES = { combat = L["In combat"], calm = L["Calm Timer"], nocombat = L["Out of combat"],
				camera = L["In a camera mode"], enemy = L["Enemy targeted"], friendly = L["Friend targeted"],
				near = L["Near (11 yards)"], near28 = L["Near (28 yards)"], world = L["Open world"], city = L["Cities"],
				inn = L["Inns"], bg = L["BGs & arenas"], instance = L["Instances"], dungeon = L["Dungeons"],
				raid = L["Raids"], group = L["Grouped"] }

			-- What's set apart from the usual on a row, for its chips: { text,
			-- what (fade: an opacity; when: its When; nil: the rest), column
			-- (mark, plate or when: the mark's only in the row's tip) }. Nothing
			-- at 100%, normal size, no Also color and When on Always.
			local function RowChips(kind)
				local db, list = ns.GetDB(), {}
				local alpha = ns.TargetMarkSetting("Alpha", kind) or 1
				if alpha < 1 then
					list[#list + 1] = { ("%d%%"):format(alpha * 100 + 0.5), "fade", "plate" }
				end
				local key = kind .. "When"
				local rule = db.frameRules and db.frameRules[key]
				if type(rule) == "string" and rule:find("%S") then
					list[#list + 1] = { rule, "when", "when" }
				elseif not db[key] then
					local ticked = {}
					for _, word in ipairs(ns.MARK_WHEN_WORDS) do
						if db[key .. word[2]] then ticked[#ticked + 1] = WHEN_NAMES[word[1]] end
					end
					list[#list + 1] = { #ticked == 0 and L["Never"] or #ticked == 1 and ticked[1]
						or ticked[1] .. " +" .. (#ticked - 1), "when", "when" }
				end
				-- (The colors' chip with a swatch of the color they take: swatch.)
				local tintKind = ns.TargetMarkTintKind and ns.TargetMarkTintKind(kind) or kind
				local swatch = ns.TargetPlateColour and { ns.TargetPlateColour(nil, tintKind) } or nil
				if ns.MarkRowBase(kind) == "aggro" and ns.TargetMarkOwn("AlsoSame", kind) then
					list[#list + 1] = { L["Your target's"], nil, "plate", swatch = swatch }
				else
					local parts = {}
					for _, part in ipairs(ALSO_PARTS) do
						if ns.TargetMarkAlso("Color" .. part[1], kind) then parts[#parts + 1] = ALSO_SHORT[part[1]] end
					end
					if #parts > 0 then list[#list + 1] = { table.concat(parts, ", "), nil, "plate", swatch = swatch } end
				end
				if ns.PlateRowHasLook and ns.PlateRowHasLook(kind) then
					list[#list + 1] = { L["Own look"], nil, "plate" }
				end
				local size = ns.TargetMarkSetting("Size", kind) or 1
				if math.abs(size - 1) > 0.001 and ns.TargetMarkSetting("Style", kind) ~= "none" then
					list[#list + 1] = { (L["Size %d%%"]):format(size * 100 + 0.5), nil, "mark" }
				end
				local markAlpha = ns.TargetMarkSetting("Opacity", kind) or 1
				if markAlpha < 1 and ns.TargetMarkSetting("Style", kind) ~= "none" then
					list[#list + 1] = { (L["Mark %d%%"]):format(markAlpha * 100 + 0.5), "fade", "mark" }
				end
				local sizes = ns.plateSizes or {}
				local width = sizes.width and ns.TargetMarkSetting("PlateWidth", kind) or 1
				local height = sizes.height and ns.TargetMarkSetting("PlateHeight", kind) or 1
				if not sizes.height and math.abs(width - 1) > 0.001 then
					list[#list + 1] = { (L["Plate width %d%%"]):format(width * 100 + 0.5), nil, "plate" }
				elseif math.abs(width - height) > 0.001 then
					list[#list + 1] = { (L["Plate size %d%% x %d%%"]):format(width * 100 + 0.5, height * 100 + 0.5), nil,
						"plate" }
				elseif math.abs(width - 1) > 0.001 then
					list[#list + 1] = { (L["Plate size %d%%"]):format(width * 100 + 0.5), nil, "plate" }
				end
				return list
			end
			-- (Chip colors: an opacity amber, a When blue, the rest grey.)
			-- (The mock, 2026-11-25: one dark chip with light words, no colored ones.)
			local CHIP_COLORS = {}
			local CHIP_PLAIN = { 0.115, 0.105, 0.09, 0.92, 0.9, 0.85 }

			-- The rows, each made the first time it's on the grid; a drawer each,
			-- open while opened says so (kept till /reload).
			local rows, moves, drawers, opened = {}, {}, {}, {}
			local MakeRow -- (below)
			local function RowList()
				local list = {}
				for _, id in ipairs(ns.TargetMarkOrder()) do list[#list + 1] = id end
				list[#list + 1] = "others"
				return list
			end
			local function Group(id) return ns.MarkRowBase(id) == "others" end
			-- (Whether row other is for all of row id's units and more: the same
			-- kind, or Units or Aggro for all of its, its Whos, any distance or the
			-- same.)
			local function Covers(other, id)
				local base, reaction, _, distance = ns.MarkRowBase(id)
				local otherBase, otherReaction, _, otherDistance = ns.MarkRowBase(other)
				if base == "others" or otherBase == "others" then return false end
				local flags = ns.MARK_UNIT_FLAGS[base] or ns.MARK_AGGRO_FLAGS[base]
				local otherFlags = ns.MARK_UNIT_FLAGS[otherBase] or ns.MARK_AGGRO_FLAGS[otherBase]
				if flags and otherFlags then
					for letter in flags:gmatch(".") do
						if not otherFlags:find(letter, 1, true) then return false end
					end
				elseif otherBase ~= base then
					return false
				end
				if otherReaction then
					if not reaction then return false end
					for who in reaction:gmatch("%u%l+") do
						if not otherReaction:find(who, 1, true) then return false end
					end
				end
				if otherDistance and otherDistance ~= distance then return false end
				return otherBase ~= base or otherReaction ~= reaction or otherDistance ~= distance
			end
			function grid:Refresh()
				local list = RowList()
				local at = {}
				for i, id in ipairs(list) do
					at[id] = i
					if not rows[id] then MakeRow(id) end
				end
				for id, row in pairs(rows) do
					if not at[id] then
						row:Hide()
						drawers[id]:Hide()
						drawers[id].searchAlways = false
					end
				end
				local y = 0
				for i, id in ipairs(list) do
					local row, drawer = rows[id], drawers[id]
					row:ClearAllPoints()
					row:SetPoint("TOPLEFT", grid, "TOPLEFT", 0, -y)
					row:Show()
					-- (The row in the preview: a gold band behind it and a bar at its left.)
					if not row.picked then
						row.picked = row:CreateTexture(nil, "BACKGROUND", nil, 1)
						row.picked:SetAllPoints()
						row.picked:SetColorTexture(1, 0.82, 0, 0.14)
						row.pickedBar = row:CreateTexture(nil, "ARTWORK")
						row.pickedBar:SetPoint("TOPLEFT")
						row.pickedBar:SetPoint("BOTTOMLEFT")
						row.pickedBar:SetWidth(2)
						row.pickedBar:SetColorTexture(1, 0.82, 0, 0.9)
					end
					row.picked:SetShown(id == previewed and not row.PaintCard)
					row.pickedBar:SetShown(id == previewed and not row.PaintCard)
					if row.PaintCard then
						row.isPicked = id == previewed
						row:PaintCard()
					end
					y = y + ROW_H + (row.PaintCard and 4 or 0) -- (look C: a gap between the cards)
					if moves[id] then
						-- (the grip while there's another row of its group to move past)
						local others = false
						for j, other in ipairs(list) do if j ~= i and Group(other) == Group(id) then others = true end end
						moves[id].grip:SetShown(others)
					end
					-- (A row for some units under a row of its kind for more of
					-- them: that one sets first. Its Who and Distance in orange.)
					local below = false
					for j = 1, i - 1 do
						below = below or Covers(list[j], id) and list[j]
					end
					row.below = below
					row.number:SetText(id ~= "others" and i or "")
					row:SetName()
					-- (Its drawer: a closed one's settings still count for page
					-- search, which opens it.)
					drawer.searchAlways = true
					row.toggle:SetNormalTexture(opened[id] and "Interface\\Buttons\\UI-MinusButton-Up"
						or "Interface\\Buttons\\UI-PlusButton-Up")
					if opened[id] then
						drawer:ClearAllPoints()
						drawer:SetPoint("TOPLEFT", grid, "TOPLEFT", DRAWER_X, -y)
						drawer:Show()
						y = y + drawer:GetHeight() + 4
					else
						drawer:Hide()
					end
				end
				grid:SetHeight(math.max(y, 1))
			end
			controls[#controls + 1] = grid
			content.markGrid = grid -- (the Default Plate Style tab's Customize: its Default row's Look)
			RecordKey(content, "markOrder")
			-- (Right-click: folds or opens it, the preview left on its pick.)
			local function Toggle(id, button)
				opened[id] = not opened[id]
				grid:Refresh()
				if button ~= "RightButton" then preview:Pick(id) end
			end
			-- (A row picked for the preview: lit here.)
			preview.OnPicked = function()
				grid:Refresh()
				-- (The editor on the row picked: one pick for both.)
				local editor = content.plateEditor
				if editor and editor.variant ~= previewed then
					editor.variant = previewed
					editor:Redraw()
				end
			end
			-- (A plate clicked in the preview: its row opened.)
			preview.OnPlateClick = function(id)
				opened[id] = true
				grid:Refresh()
			end
			grid.Open = preview.OnPlateClick -- (a row's drawer opened: the tests, /cine debug stylestudio)
			local function SetOrder(order)
				ns.GetDB().markOrder = table.concat(order, ",")
				if ns.PlateStudioVariants then ns.PlateStudioVariants() end -- (the editor's variants: the rows)
				Refresh()
				Changed()
			end
			local function Order()
				local order = {}
				for i, each in ipairs(ns.TargetMarkOrder()) do order[i] = each end
				return order
			end
			-- A row's grip: drag it up or down to move the row (the user 2026-11-25: the arrows
			-- weren't even aligned, "make them draggable with that one dotted square icon"). A gold line
			-- shows where it lands; Default's rows (others) stay at the bottom, as the arrows kept them.
			local dropLine
			local function Grip(row, kind)
				local grip = CreateFrame("Button", nil, row)
				grip:SetSize(12, 18)
				grid.grips = grid.grips or {} -- (the tests read them)
				grid.grips[#grid.grips + 1] = grip
				grip:SetPoint("LEFT", row, "LEFT", 2, 0)
				for c = 0, 1 do
					for r = 0, 2 do
						local dot = grip:CreateTexture(nil, "ARTWORK")
						dot:SetColorTexture(0.78, 0.74, 0.66, 0.9)
						dot:SetSize(2, 2)
						dot:SetPoint("TOPLEFT", 3 + c * 4, -4 - r * 4)
					end
				end
				local lit = grip:CreateTexture(nil, "HIGHLIGHT")
				lit:SetAllPoints()
				lit:SetColorTexture(1, 1, 1, 0.1)
				Tooltip(grip, L["Drag to move this row. A plate tries the rows from the top down."])
				grip:RegisterForDrag("LeftButton")
				local target
				-- (Where the cursor would put it: before the first movable row whose middle is under it.)
				local function Target()
					local scale = grid:GetEffectiveScale()
					local _, cy = GetCursorPosition()
					cy = cy / scale
					local order, last = ns.TargetMarkOrder(), nil
					for i, id in ipairs(order) do
						local each = rows[id]
						if Group(id) == Group(kind) and each and each:IsShown() then
							local top, bottom = each:GetTop(), each:GetBottom()
							if top and bottom and cy > (top + bottom) / 2 then return i, each, "TOP" end
							last = { i + 1, each }
						end
					end
					if last then return last[1], last[2], "BOTTOM" end
				end
				grip:SetScript("OnDragStart", function()
					row:SetAlpha(0.55)
					if not dropLine then
						dropLine = grid:CreateTexture(nil, "OVERLAY")
						dropLine:SetColorTexture(1, 0.82, 0, 0.95)
						dropLine:SetHeight(2)
					end
					ns.SetOnUpdate(grip, function()
						local i, at, side = Target()
						target = i
						dropLine:ClearAllPoints()
						if at then
							dropLine:SetPoint(side .. "LEFT", at, side .. "LEFT", 0, 0)
							dropLine:SetPoint(side .. "RIGHT", at, side .. "RIGHT", 0, 0)
							dropLine:Show()
						else
							dropLine:Hide()
						end
					end)
				end)
				grip:SetScript("OnDragStop", function()
					ns.SetOnUpdate(grip, nil)
					row:SetAlpha(1)
					if dropLine then dropLine:Hide() end
					if not target then return end
					local order, from = Order(), nil
					for i, id in ipairs(order) do if id == kind then from = i end end
					if not from or target == from or target == from + 1 then return end
					table.remove(order, from)
					table.insert(order, target > from and target - 1 or target, kind)
					target = nil
					SetOrder(order)
				end)
				return grip
			end
			-- The next free row of a kind, Who and Distance: its own id while it
			-- isn't on the grid (Default's always is), else the first number
			-- free; nil with all of them taken.
			local function FreeRow(base, reaction, distance)
				local first, on = base .. (reaction or "") .. (distance or ""), {}
				for _, id in ipairs(ns.TargetMarkOrder()) do on[id] = true end
				if first ~= "others" and not on[first] then return first end
				for copy = 2, ns.MARK_COPIES do
					if not on[first .. copy] then return first .. copy end
				end
			end
			-- An added row, its look a copy of the first of its kind, Who and Distance (that
			-- one itself: its own look if it had one, else its kind's or its own
			-- to start with, as Normal NPC - Enemy's 40%), written out so its cells
			-- show it; its When afresh: Always, or its kind's rule (Core's
			-- MARK_ROW_RULES), every role. Just above the first row of its kind,
			-- or after the rest.
			local MARK_COPY = { "Show", "Style", "Color", "R", "G", "B", "Size", "Bob", "Alpha", "AlsoSame", "Opacity",
				"PlateWidth", "PlateHeight", "PlateColor", "PlateR", "PlateG", "PlateB" }
			-- (Fresh: its kind's defaults instead, at the end of the grid, opened.)
			local function AddRow(id, fresh)
				local db = ns.GetDB()
				local base, reaction, _, distance = ns.MarkRowBase(id)
				local first = base .. (reaction or "") .. (distance or "")
				for _, key in ipairs(MARK_COPY) do
					if fresh then
						db[MarkKey(id, key)] = ns.DEFAULTS[MarkKey(base, key)]
					else
						db[MarkKey(id, key)] = ns.TargetMarkOwn(key, first)
					end
				end
				for _, part in ipairs({ "Name", "Bar", "Border" }) do
					if fresh then
						db[id .. "Color" .. part] = ns.DEFAULTS[base .. "Color" .. part] and true or false
					else
						db[id .. "Color" .. part] = ns.TargetMarkOwn("Color" .. part, first) and true or false
					end
				end
				-- (Its plate color - to start with: it leaves the plate's colors to
				-- the rows below till you pick one.)
				db[MarkKey(id, "PlateColor")] = "-"
				db[MarkKey(id, "AlsoSame")] = false
				-- (Ticked: the rows to start with are unticked since 2026-12-09, a
				-- copy of one or its kind's default would be too.)
				db[MarkKey(id, "Show")] = true
				local rule = ns.MARK_ROW_RULES[first]
				db[id .. "When"] = not rule
				for _, word in ipairs(ns.MARK_WHEN_WORDS) do
					db[id .. "When" .. word[2]] = false
				end
				db.frameRules = db.frameRules or {}
				db.frameRules[id .. "When"] = rule
				-- (No name of its own, as any new row: not a removed one's left
				-- saved, nor a default row's ("" for those: Core's
				-- SMART_ROW_NAMES). The user 2026-12-09: "Start blank".)
				db.markNames = db.markNames or {}
				db.markNames[id] = ns.SMART_ROW_NAMES[id] and "" or nil
				local order = Order()
				local at = #order + 1
				for i, each in ipairs(order) do
					if not fresh and ns.MarkRowBase(each) == base then at = i break end
				end
				table.insert(order, at, id)
				if fresh then opened[id] = true end
				SetOrder(order)
				preview:Pick(id)
			end
			local function RemoveRow(id)
				local order = {}
				for _, each in ipairs(ns.TargetMarkOrder()) do
					if each ~= id then order[#order + 1] = each end
				end
				SetOrder(order)
			end

			-- Picking a row: a Kind; for Aggro and Units a Type (which of them:
			-- Units' ticks, any mix of Normal NPC, Elite NPC, Players and Minions);
			-- a Who (ticks of that kind's own: none for the aggro rows, no Neutral
			-- without NPCs; all ticked is Any); a Distance (Core's MARK_DISTANCES).
			-- In each drawer (Default's own aside) for changing its row. A pick:
			-- { kind, type, who, distance }, Kind and Type naming a row kind
			-- (Core's MARK_ROW_KINDS), who "Any" or one or more ("EnemyNeutral").
			local ADD_KINDS = {
				{ "target", L["Target"] }, { "softtarget", L["Soft target"] }, { "focus", L["Focus"] },
				{ "mouseover", L["Mouseover"] },
				{ "aggro", L["Aggro"], { { "aggro", L["On you"] }, { "aggroother", L["Not on you"] },
					{ "aggrononank", L["On a non-tank"] }, { "aggrohealer", L["On a healer"] } } },
				{ "tapped", L["Not your kill"] },
				-- (Aggro's and Units' Type is ticks; these their steps on a client
				-- without menus, and their names for those mixes.)
				{ "units", L["Units"], { { "all", L["Any unit"] }, { "npcs", L["NPC"] }, { "npc", L["Normal NPC"] },
					{ "elite", L["Elite NPC"] }, { "players", L["Players"] }, { "minions", L["Minions"] } } },
				{ "others", L["Default"] },
			}
			-- (Their ticks, by Core's letters: the Aggro ones in two groups, who and
			-- role, at least one of each.)
			local TICKS = {
				units = { flags = ns.MARK_UNIT_FLAGS, Kind = ns.MarkUnitKind, all = "nepm",
					{ "n", L["Normal NPC"] }, { "e", L["Elite NPC"] }, { "p", L["Players"] }, { "m", L["Minions"] } },
				aggro = { flags = ns.MARK_AGGRO_FLAGS, Kind = ns.MarkAggroKind, all = "yothd",
					{ "y", L["You"] }, { "o", L["Not you"] }, { "t", L["Tank"], divider = true }, { "h", L["Healer"] },
					{ "d", L["DPS"] } },
			}
			local function KindInfo(pick)
				for _, kind in ipairs(ADD_KINDS) do
					if kind[1] == pick.kind then return kind end
				end
				return ADD_KINDS[1]
			end
			-- (The row kind picked: Kind's own, or its Type's.)
			local function PickedKind(pick)
				local kind = KindInfo(pick)
				return kind[3] and (pick.type or kind[3][1][1]) or kind[1]
			end
			local function KindChoices()
				local list = {}
				for _, kind in ipairs(ADD_KINDS) do list[#list + 1] = { value = kind[1], text = kind[2] } end
				return list
			end
			local function TypeChoices(pick)
				local list = {}
				for _, kind in ipairs(KindInfo(pick)[3] or {}) do list[#list + 1] = { value = kind[1], text = kind[2] } end
				return list
			end
			local function WhoChoices(pick)
				local list = { { value = "Any", text = L["Any"] } }
				for _, who in ipairs(ns.MARK_ROW_KINDS[PickedKind(pick)] or {}) do
					list[#list + 1] = { value = who, text = REACTION_NAMES[who] }
				end
				return list
			end
			-- (Within / Past each of ns.YARD_STEPS, 2026-12-25; 40 not for friends
			-- alone, whom nothing measures there. A row's own older distance,
			-- 11 / 28 / 40 or a box's yards of 2026-11-25, stays listed for it, as it works.)
			local function DistanceChoices(pick)
				local list = { { value = "Any", text = L["Any distance"] } }
				for _, side in ipairs({ "In", "Past" }) do
					for _, yards in ipairs(ns.YARD_STEPS) do
						if yards <= ns.FRIEND_YARDS_MAX or not (pick and pick.who == "Friendly") then
							local value = side .. yards .. "y"
							list[#list + 1] = { value = value, text = DistanceName(value) }
						end
					end
				end
				list[#list + 1] = { value = "OutOfRange", text = DISTANCE_NAMES.OutOfRange }
				list[#list + 1] = { value = "NearAggro", text = DISTANCE_NAMES.NearAggro }
				local own = pick and pick.distance
				local listed = false
				for _, choice in ipairs(list) do listed = listed or choice.value == own end
				if own and not listed and DistanceName(own) then
					table.insert(list, 4, { value = own, text = DistanceName(own) })
				end
				return list
			end
			-- (A Who of those ticked the row kind picked has: none or all of them,
			-- Any. Whether one's ticked, and ticking or unticking one; the last
			-- one ticked stays.)
			local function WhoOf(pick, ticked)
				local whos, on = ns.MARK_ROW_KINDS[PickedKind(pick)] or {}, ""
				for _, who in ipairs(whos) do
					if ticked[who] then on = on .. who end
				end
				local all = ""
				for _, who in ipairs(whos) do all = all .. who end
				return (on == "" or on == all) and "Any" or on
			end
			local function WhoOn(pick, who)
				return pick.who == "Any" or pick.who:find(who, 1, true) ~= nil
			end
			local function KeepWho(pick)
				local ticked = {}
				for _, who in ipairs(ns.MARK_REACTIONS) do ticked[who] = WhoOn(pick, who) end
				pick.who = WhoOf(pick, ticked)
			end
			local function ToggleWho(pick, who)
				local ticked, count = {}, 0
				for _, each in ipairs(ns.MARK_ROW_KINDS[PickedKind(pick)] or {}) do
					ticked[each] = WhoOn(pick, each)
					if ticked[each] then count = count + 1 end
				end
				if ticked[who] and count == 1 then return false end
				ticked[who] = not ticked[who]
				pick.who = WhoOf(pick, ticked)
				return true
			end
			-- (Aggro's and Units' ticks: whether one's ticked, and ticking or
			-- unticking one; not the last one ticked, of a group for Aggro.)
			local function TypeOn(pick, letter)
				local ticks = TICKS[pick.kind]
				return ticks ~= nil and (ticks.flags[PickedKind(pick)] or ""):find(letter, 1, true) ~= nil
			end
			local function ToggleType(pick, letter)
				local ticks = TICKS[pick.kind]
				local flags = ticks and ticks.flags[PickedKind(pick)] or ""
				local new = ticks and ticks.Kind(TypeOn(pick, letter) and flags:gsub(letter, "") or flags .. letter)
				if not new then return false end
				pick.type = new
				KeepWho(pick)
				return true
			end
			-- (A row's own pick, from its id.)
			local function PickOf(id)
				local base, reaction, _, distance = ns.MarkRowBase(id)
				local pick = { kind = base, who = reaction or "Any", distance = distance or "Any" }
				for _, kind in ipairs(ADD_KINDS) do
					for _, sub in ipairs(kind[3] or {}) do
						if sub[1] == base then pick.kind, pick.type = kind[1], base end
					end
				end
				for family, ticks in pairs(TICKS) do
					if ticks.flags[base] then pick.kind, pick.type = family, base end
				end
				return pick
			end
			-- (The row a pick names, without its number.)
			local function PickedFirst(pick)
				return PickedKind(pick) .. (pick.who ~= "Any" and pick.who or "") .. (pick.distance ~= "Any" and pick.distance or "")
			end
			-- (With ticks, { Items(), On(value), Toggle(value): false if it can't,
			-- Text() } as Choices, Get and Set: ticks in the menu, kept open for
			-- ticking more; Choices, Get and Set still step a client without menus.)
			local function Choice(parent, width, Choices, Get, Set, ticks)
				local ok, dropdown = ns.MenuDropdown(parent)
				if ok and dropdown and dropdown.SetupMenu then
					dropdown:SetWidth(width)
					dropdown:SetupMenu(function(_, root)
						if ticks then
							for _, item in ipairs(ticks.Items()) do
								if item.divider then ns.MenuDivider(root) end
								root:CreateCheckbox(item.text, function() return ticks.On(item.value) end, function()
									if ticks.Toggle(item.value) then Refresh() end
									return MenuResponse and MenuResponse.Refresh
								end)
							end
							return
						end
						for _, choice in ipairs(Choices()) do
							root:CreateRadio(choice.text, function() return Get() == choice.value end, function()
								Set(choice.value)
								Refresh()
							end)
						end
					end)
					if ticks and dropdown.SetSelectionText then
						dropdown:SetSelectionText(function() return ticks.Text() end)
					end
					dropdown.Refresh = function(self) self:GenerateMenu() end
				else
					dropdown = ns.PanelButton(parent)
					dropdown:SetSize(width, 22)
					dropdown:SetScript("OnClick", function()
						local list, now = Choices(), 0
						for i, choice in ipairs(list) do
							if Get() == choice.value then now = i end
						end
						Set(list[now % #list + 1].value)
						Refresh()
					end)
					dropdown.Refresh = function(self)
						for _, choice in ipairs(Choices()) do
							if Get() == choice.value then self:SetText(choice.text) end
						end
					end
				end
				dropdown.searchSkip = true
				controls[#controls + 1] = dropdown
				return dropdown
			end
			-- Kind, Type, Who and Distance dropdowns for a pick, in a line from
			-- first's right (Type and Who only with a choice to make; the rest
			-- close up to the left); changed: after each pick. Returns the Kind
			-- dropdown and a fn placing them (and after, if given, after the last).
			local function PickLine(parent, pick, widths, changed)
				local kindPick = Choice(parent, widths[1], KindChoices, function() return pick.kind end, function(value)
					pick.kind, pick.type = value, nil
					KeepWho(pick)
					changed()
				end)
				Tooltip(kindPick, L["What kind of plate this row is for."])
				-- (Aggro's and Units': ticks.)
				local typePick = Choice(parent, widths[2], function() return TypeChoices(pick) end,
					function() return PickedKind(pick) end, function(value)
						pick.type = value
						KeepWho(pick)
						changed()
					end, {
						Items = function()
							local list = {}
							for _, tick in ipairs(TICKS[pick.kind] or {}) do
								list[#list + 1] = { value = tick[1], text = tick[2], divider = tick.divider }
							end
							return list
						end,
						On = function(letter) return TypeOn(pick, letter) end,
						Toggle = function(letter)
							if not ToggleType(pick, letter) then return false end
							changed()
							return true
						end,
						Text = function()
							local kind = PickedKind(pick)
							for _, choice in ipairs(TypeChoices(pick)) do
								if choice.value == kind then return choice.text end
							end
							return AutoRowInfo(kind).label
						end,
					})
				Tooltip(typePick, L["Which units of that kind this row is for."])
				local whoPick = Choice(parent, widths[3], function() return WhoChoices(pick) end,
					function() return pick.who end, function(value)
						pick.who = value
						changed()
					end, {
						Items = function()
							local list = {}
							for _, who in ipairs(ns.MARK_ROW_KINDS[PickedKind(pick)] or {}) do
								list[#list + 1] = { value = who, text = REACTION_NAMES[who] }
							end
							return list
						end,
						On = function(who) return WhoOn(pick, who) end,
						Toggle = function(who)
							if not ToggleWho(pick, who) then return false end
							changed()
							return true
						end,
						Text = function() return pick.who == "Any" and L["Any"] or WhoName(pick.who) end,
					})
				Tooltip(whoPick, L["Tick Enemy, Neutral or Friendly to limit this row to those. Tick all three for any."])
				local distancePick = Choice(parent, widths[4], function() return DistanceChoices(pick) end,
					function() return pick.distance end,
					function(value)
						pick.distance = value
						changed()
					end)
				Tooltip(distancePick, L["How far from you the units must be."])
				-- What measures a yards distance on this character, after the
				-- dropdown: "30 yd" (Frames' ns.YardsRingInfo: your spell nearest
				-- it), the spell in the dropdown's tip. Nothing for the rest.
				local measured = parent:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
				measured:SetJustifyH("LEFT")
				-- (For /cine debug platerange: each line's pick and hint.)
				ns.yardsHints = ns.yardsHints or setmetatable({}, { __mode = "k" })
				ns.yardsHints[measured] = pick
				local function Yards()
					local _, yards = ns.MarkDistanceYards(pick.distance)
					return yards
				end
				local function MeasuredText()
					local yards = Yards()
					if not yards or not ns.YardsRingInfo then return "", "" end
					local calm, calmName, fight, fightName = ns.YardsRingInfo(yards)
					if not calm then return L["can't measure"], L["Nothing on this character measures distance."] end
					if calm == yards and fight == yards then return "", "" end -- (just what's picked)
					local short = (L["%d yd"]):format(calm)
					local tip = (L["Measured with %s (%d yards)."]):format(calmName, calm)
					if fight and fight ~= calm then
						short = short .. "*"
						tip = tip .. "\n" .. (L["In fights: %s (%d yards)."]):format(fightName, fight)
					elseif not fight then
						tip = tip .. "\n" .. L["In fights nothing measures it."]
					end
					return short, tip
				end
				distancePick:HookScript("OnEnter", function(self)
					local _, tip = MeasuredText()
					if tip ~= "" and GameTooltip:IsOwned(self) then
						GameTooltip:AddLine(tip, 1, 1, 1, true)
						GameTooltip:Show()
					end
				end)
				return kindPick, function(after)
					local kind = KindInfo(pick)
					typePick:SetShown(kind[3] ~= nil)
					whoPick:SetShown(#(ns.MARK_ROW_KINDS[PickedKind(pick)] or {}) > 0)
					local hasYards = Yards() ~= nil
					measured:SetShown(hasYards)
					if hasYards then measured:SetText((MeasuredText())) end
					local last = kindPick
					for _, each in ipairs({ typePick, whoPick, distancePick, measured, after }) do
						if each:IsShown() then
							each:ClearAllPoints()
							each:SetPoint("LEFT", last, "RIGHT", 6, 0)
							last = each
						end
					end
				end
			end

			-- A row made another kind, Who or Distance, in its place: its look,
			-- When, roles and name go over to the new id (the next free of them),
			-- the old id's back to its defaults. Nothing with five of them on the grid.
			local MARK_PARTS = { "Name", "Bar", "Border" }
			local function RetypeRow(id, pick)
				local db = ns.GetDB()
				local base, reaction, _, distance = ns.MarkRowBase(id)
				if PickedFirst(pick) == base .. (reaction or "") .. (distance or "") then return end
				local new = FreeRow(PickedKind(pick), pick.who ~= "Any" and pick.who or nil,
					pick.distance ~= "Any" and pick.distance or nil)
				if not new then return end
				local keys = {}
				for _, key in ipairs(MARK_COPY) do
					db[MarkKey(new, key)] = ns.TargetMarkOwn(key, id)
					keys[#keys + 1] = MarkKey(id, key)
				end
				for _, part in ipairs(MARK_PARTS) do
					db[new .. "Color" .. part] = ns.TargetMarkOwn("Color" .. part, id) and true or false
					keys[#keys + 1] = id .. "Color" .. part
				end
				db[new .. "When"] = db[id .. "When"]
				keys[#keys + 1] = id .. "When"
				for _, word in ipairs(ns.MARK_WHEN_WORDS) do
					db[new .. "When" .. word[2]] = db[id .. "When" .. word[2]]
					keys[#keys + 1] = id .. "When" .. word[2]
				end
				local profile = ns.ProfileBase()
				for _, key in ipairs(keys) do db[key] = profile[key] end
				if type(db.frameRules) == "table" then
					db.frameRules[new .. "When"], db.frameRules[id .. "When"] = db.frameRules[id .. "When"], nil
				end
				db.markNames = db.markNames or {}
				local own = db.markNames[id]
				if own == nil then own = ns.SMART_ROW_NAMES[id] end -- (a default row's name goes with it)
				-- (None to carry onto a default row's id: blank, not its default name.)
				if own == nil and ns.SMART_ROW_NAMES[new] then own = "" end
				db.markNames[new], db.markNames[id] = own, nil
				opened[new], opened[id] = opened[id], nil
				local order = Order()
				for i, each in ipairs(order) do
					if each == id then order[i] = new end
				end
				SetOrder(order)
				preview:Pick(new)
			end
			-- A row copied: the next free of its kind, Who and Distance, with its
			-- look, When, roles and name (marked a copy), just below it, opened.
			-- Nothing with five of them on the grid.
			local function CopyRow(id)
				local db = ns.GetDB()
				local base, reaction, _, distance = ns.MarkRowBase(id)
				local new = FreeRow(base, reaction, distance)
				if not new then return end
				for _, key in ipairs(MARK_COPY) do
					db[MarkKey(new, key)] = ns.TargetMarkOwn(key, id)
				end
				for _, part in ipairs(MARK_PARTS) do
					db[new .. "Color" .. part] = ns.TargetMarkOwn("Color" .. part, id) and true or false
				end
				db[new .. "When"] = db[id .. "When"]
				for _, word in ipairs(ns.MARK_WHEN_WORDS) do
					db[new .. "When" .. word[2]] = db[id .. "When" .. word[2]]
				end
				if type(db.frameRules) == "table" then db.frameRules[new .. "When"] = db.frameRules[id .. "When"] end
				db.markNames = db.markNames or {}
				local own = ns.MarkRowOwnName(db, id)
				db.markNames[new] = own and ns.Utf8Cut((L["%s (copy)"]):format(own), 40)
					or (ns.SMART_ROW_NAMES[new] and "" or nil) -- (blank on a default row's id too)
				local order = Order()
				local at = #order + 1
				for i, each in ipairs(order) do
					if each == id then at = i + 1 end
				end
				table.insert(order, at, new)
				opened[new] = true
				SetOrder(order)
				preview:Pick(new)
			end
			-- (The row actions as the grid's buttons call them, for offline tests
			-- (Tools/offline/markrownamematrix.lua). Dev copy only.)
			if ns.isDev then
				ns.markRowActions = { Add = AddRow, Remove = RemoveRow, Retype = RetypeRow, Copy = CopyRow,
					Free = FreeRow, PickOf = PickOf }
			end

			-- Look: a Look panel, as the Style pages': the bar's texture and
			-- border, the name's font, size, outline and shadow; and beside it
			-- the level box (Forever's). Each the Default row's to start (its
			-- own: the plate's usual look), in keys as the row's others
			-- (PlateRowLook.lua's, nil while it's the Default row's).
			-- A row's drawer's editor (the mock, 2026-11-25): its own preview (the one Preview
			-- list) and Nameplate Style's editor on that row alone, made as the drawer first
			-- opens; the drawer as tall as they need, the grid laid out again as it changes.
			function grid.BuildRowEditor(kind, drawer, width, top)
				-- (No previewer of its own since 2026-12-16, the user: the Smart tab's one stage over the rows,
				-- starting on the Default row, follows the row picked (preview:Pick, Toggle's click). Its editor
				-- takes that stage for its hover looks; the click boxes on it are the page's, noSpots.)
				local made = false
				local function Make()
					if made or not ns.StyleEditorPage then return end
					made = true
					local host = ns.StyleEditorPage(nil, drawer, nil, "plates", { free = true, variant = kind, only = true,
						preview = preview, noSpots = true, width = width - 12, lookC = ns.LOOK_C and true or nil })
					host.holder:SetPoint("TOPLEFT", drawer, "TOPLEFT", 6, -top)
					drawer.rowEditor = host
					local fitting
					local function Fit()
						local h = host.holder:GetHeight() or 0
						local want = top + h + 10
						if math.abs((drawer:GetHeight() or 0) - want) > 0.5 then
							drawer:SetHeight(want)
							if not fitting then
								fitting = true
								C_Timer.After(0, function() fitting = false if drawer:IsShown() then grid:Refresh() end end)
							end
						end
					end
					hooksecurefunc(host, "Redraw", Fit)
					drawer.FitRow = Fit
					Fit()
					grid:Refresh()
				end
				drawer:HookScript("OnShow", Make)
				if drawer:IsShown() then Make() end
			end

			function grid.BuildLookLine(kind, _, drawer, At)
				local LOOK_DEFAULT = ns.PLATE_LOOK_DEFAULTS
				for _, key in ipairs(ns.PLATE_LOOK_KEYS) do RecordKey(content, MarkKey(kind, key)) end
				for _, part in ipairs(ALSO_PARTS) do RecordKey(content, kind .. "Color" .. part[1]) end
				local function IsCustom()
					-- (The Default row's look always counts.)
					if kind == "others" then return true end
					return ns.TargetMarkOwn("PlateColor", kind) == "custom"
						and not (ns.MarkRowBase(kind) == "aggro" and ns.TargetMarkOwn("AlsoSame", kind))
				end
				-- (2026-11-25: its settings are this row's variant in the Default tab's editor
				-- (Style/Studio/Frames/Nameplates.lua); the button goes there with the row picked.
				-- Not the Studio window: its links are hidden, the user, 2026-11-25.)
				local button = ns.PanelButton(drawer)
				button:SetSize(120, 22)
				button:SetScript("OnClick", function()
					if ShowPart then ShowPart(1) end
					if ns.SetPageSwitchKey and switch then ns.SetPageSwitchKey(content, "handlePlateStyle", switch) end
					if content.plateEditor then content.plateEditor:Pick("health", kind) end
				end)
				if button then
					grid.lookButtons = grid.lookButtons or {}
					grid.lookButtons[kind] = button
					button:SetParent(drawer)
					button:ClearAllPoints()
					At("Plate", button, LABEL_W + 106)
					-- (Its words: what the row has of its own, else Customize. Only on Custom.)
					button.Refresh = function(self)
						self:SetShown(IsCustom())
						local parts = {}
						for _, each in ipairs({ { "LookTexture", L["Texture"] }, { "LookBorder", L["Border"] },
							{ "LookFont", L["Font"] }, { "LookTextSize", L["Size"] }, { "LookOutline", L["Outline"] },
							{ "LookShadow", L["Shadow"] }, { "LookGradient", L["Gradient"] } }) do
							local value = ns.GetDB() and ns.GetDB()[MarkKey(kind, each[1])]
							if value ~= nil and value ~= LOOK_DEFAULT[each[1]] then parts[#parts + 1] = each[2] end
						end
						self:SetText(#parts > 0 and table.concat(parts, " · ") or L["Customize"])
						self:SetWidth(math.max(120, self:GetFontString():GetStringWidth() + 30))
					end
					Tooltip(button, L["This row's own look on its plates, in the Style Studio."])
					controls[#controls + 1] = button
				end
			end

			function MakeRow(id)
				local info = RowInfo(id)
				local kind, base = id, info.base
				local row = CreateFrame("Button", nil, grid)
				row:SetSize(ROW_W, ROW_H)
				row:Hide()
				rows[kind] = row
				local hover = row:CreateTexture(nil, "HIGHLIGHT")
				hover:SetAllPoints()
				hover:SetColorTexture(1, 1, 1, 0.05)
				local line = row:CreateTexture(nil, "BACKGROUND")
				line:SetPoint("BOTTOMLEFT")
				line:SetPoint("BOTTOMRIGHT")
				line:SetHeight(1)
				line:SetColorTexture(1, 1, 1, 0.08)
				-- (Look C, 2026-12-11: each row a rounded card, gold while it's the one on the preview,
				-- a shade lighter under the mouse; painted on a pick or a hover, its art made once.)
				if ns.LOOK_C and ns.RoundBox then
					line:Hide()
					hover:SetColorTexture(1, 1, 1, 0)
					function row.PaintCard(self)
						local K = ns.LOOK_C
						local on, over = self.isPicked, self:IsMouseOver()
						ns.RoundBox(self, on and K.PICK or over and K.HOVER or K.RAISED,
							on and K.PICK_EDGE or over and K.HOVER_EDGE or K.EDGE, 8)
					end
					row:HookScript("OnEnter", row.PaintCard)
					row:HookScript("OnLeave", row.PaintCard)
					row:PaintCard()
				end
				row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
				row:SetScript("OnClick", function(_, button) Toggle(kind, button) end)
				local function Place(control, x, dy)
					control:SetPoint("LEFT", row, "LEFT", x, dy or 0)
					return control
				end
				local function Shown()
					return ns.TargetMarkSetting("Show", kind) and true or false
				end
				-- (Default stays last: no arrows.)
				if kind ~= "others" then
					moves[kind] = { grip = Grip(row, kind) }
				end

				local showKey = MarkKey(kind, "Show")
				RecordKey(content, showKey)
				local show = Place(Check(row, showKey, "", info.tip, function(value)
					ns.GetDB()[showKey] = value
					Refresh()
					Changed()
				end), SHOW_X)
				show.searchLabel = info.full

				-- Its Mark column: the mark in small over a plain grey bar (what
				-- the row does to the plate is the Plate column's), - for none.
				local preview = Place(CreateFrame("Frame", nil, row), PREVIEW_X)
				preview:SetSize(42, 22)
				if preview.SetClipsChildren then preview:SetClipsChildren(true) end
				local previewBack = preview:CreateTexture(nil, "BACKGROUND")
				previewBack:SetAllPoints()
				previewBack:SetColorTexture(0, 0, 0, 0.45)
				-- (Larger than the plate it stands for, a short bar low down: the
				-- mark over it is what to see, and round it room for brackets.)
				local holder = CreateFrame("Frame", nil, preview)
				holder:SetSize(94, 49)
				holder:SetScale(0.45)
				holder:SetPoint("CENTER")
				local bar = CreateFrame("Frame", nil, holder)
				bar:SetSize(60, 8)
				bar:SetPoint("CENTER", holder, "CENTER", 0, -16)
				bar:SetFrameLevel(holder:GetFrameLevel() + 2)
				local barEdge = bar:CreateTexture(nil, "BORDER")
				barEdge:SetPoint("TOPLEFT", -2, 2)
				barEdge:SetPoint("BOTTOMRIGHT", 2, -2)
				barEdge:SetColorTexture(0, 0, 0, 1)
				local barFill = bar:CreateTexture(nil, "ARTWORK")
				barFill:SetAllPoints()
				barFill:SetColorTexture(0.35, 0.35, 0.35, 1)
				-- (Default's: the game's own look, there being no row below it. Short,
				-- to fit its column.)
				local noMark = Label(row, "GameFontDisableSmall", kind == "others" and L["Game's"] or "-")
				noMark:SetPoint("CENTER", preview, "CENTER")
				noMark.searchSkip = true
				preview.Refresh = function()
					if not ns.MakeTargetArrow then return end
					local shown = Shown()
					local marked = ns.TargetMarkSetting("Style", kind) ~= "none"
					preview.arrow = preview.arrow or ns.MakeTargetArrow(holder, bar)
					ns.StyleTargetArrow(preview.arrow, nil, kind)
					preview.arrow:SetShown(marked)
					preview.arrow:SetAlpha(ns.TargetMarkSetting("Opacity", kind) or 1)
					holder:SetShown(marked)
					previewBack:SetShown(marked)
					noMark:SetShown(not marked)
					preview:SetAlpha(shown and 1 or 0.4)
				end
				controls[#controls + 1] = preview

				-- Its place in the order, grey before its name (set by the grid's
				-- Refresh): the first row that fits a plate decides. Default's
				-- none, as it has no arrows: it's for whatever none above fits.
				local number = Place(Label(row, "GameFontDisable", ""), NAME_X)
				number:SetWidth(NUMBER_W - 6)
				number:SetJustifyH("RIGHT")
				number.searchSkip = true
				number:SetAlpha(0) -- (the mock: no numbers, the order is the list's)
				row.number = number

				-- Its name: the kind's, its Who and number dimmed after it (orange
				-- while a row of its kind for all its units is above it).
				local name = Place(Label(row, "GameFontHighlight", ""), NAME_X + NUMBER_W)
				name:SetWidth(NAME_W - NUMBER_W)
				name:SetWordWrap(false)
				name.searchSkip = true
				function row:SetName()
					info = RowInfo(kind) -- (its own name may have changed)
					local sub = info.sub and ((self.below and " |cffff8c1a" or " |cff999999") .. info.sub .. "|r") or ""
					name:SetText(info.label .. sub)
					ns.FitText(name, NAME_W - NUMBER_W, 0.75) -- (the distance at its end is what tells two rows apart)
					name:SetAlpha(Shown() and 1 or 0.5)
				end

				-- The Plate and When columns: each its chips (RowChips' column),
				-- as many as fit (hovering the row lists them all), or a grey word
				-- when the row sets nothing there.
				local function ChipColumn(x, width, column, empty)
					local holder2 = Place(CreateFrame("Frame", nil, row), x)
					holder2:SetSize(width, 16)
					holder2.searchSkip = true
					holder2.pool = {}
					holder2.empty = Label(holder2, "GameFontDisableSmall", empty)
					holder2.empty:SetPoint("LEFT", 2, 0)
					holder2.empty.searchSkip = true
					function holder2.Fill(list)
						local at, shownChips = 0, 0
						for _, each in ipairs(list) do
							if each[3] == column then
								local i = shownChips + 1
								local chip = holder2.pool[i]
								if not chip then
									chip = CreateFrame("Frame", nil, holder2)
									chip:SetHeight(16)
									chip.back = chip:CreateTexture(nil, "BACKGROUND")
									chip.back:SetAllPoints()
									chip.text = chip:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
									chip.swatch = chip:CreateTexture(nil, "ARTWORK")
									chip.swatch:SetSize(10, 10)
									chip.swatch:SetPoint("LEFT", 4, 0)
									chip.swatchEdge = chip:CreateTexture(nil, "BORDER")
									chip.swatchEdge:SetPoint("TOPLEFT", chip.swatch, -1, 1)
									chip.swatchEdge:SetPoint("BOTTOMRIGHT", chip.swatch, 1, -1)
									chip.swatchEdge:SetColorTexture(0, 0, 0, 1)
									holder2.pool[i] = chip
								end
								chip.text:SetText(each[1])
								local swatch = each.swatch and each.swatch[1] and each.swatch
								chip.swatch:SetShown(swatch and true or false)
								chip.swatchEdge:SetShown(swatch and true or false)
								if swatch then chip.swatch:SetColorTexture(swatch[1], swatch[2], swatch[3], 1) end
								chip.text:ClearAllPoints()
								chip.text:SetPoint("CENTER", chip, "CENTER", swatch and 7 or 0, 0)
								local chipW = math.ceil(chip.text:GetStringWidth()) + 10 + (swatch and 14 or 0)
								if at + chipW > width then break end
								local c = CHIP_COLORS[each[2] or ""] or CHIP_PLAIN
								chip.back:SetColorTexture(c[1], c[2], c[3], 0.9)
								chip.text:SetTextColor(c[4], c[5], c[6])
								chip:SetWidth(chipW)
								chip:ClearAllPoints()
								chip:SetPoint("LEFT", holder2, "LEFT", at, 0)
								chip:Show()
								at, shownChips = at + chipW + 4, i
							end
						end
						for i = shownChips + 1, #holder2.pool do holder2.pool[i]:Hide() end
						holder2.empty:SetShown(shownChips == 0)
					end
					return holder2
				end
				local plateChips = ChipColumn(PLATE_X, PLATE_W, "plate", kind == "others" and L["Game's"] or "-")
				local whenChips = ChipColumn(WHEN_X, WHEN_W, "when", L["Always"])
				local chips = CreateFrame("Frame", nil, row) -- (a frame, for the page's Refresh to tell its page)
				chips:SetSize(1, 1)
				chips.searchSkip = true
				chips.Refresh = function()
					local list = RowChips(kind)
					row.chipList = list
					plateChips.Fill(list)
					whenChips.Fill(list)
					row:SetName()
				end
				controls[#controls + 1] = chips

				-- Its tip: what it's for, everything set apart, and the click.
				row:SetScript("OnEnter", function(self)
					GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
					GameTooltip:SetText(info.full, 1, 1, 1)
					GameTooltip:AddLine(info.tip, 0.8, 0.8, 0.8, true)
					for _, chip in ipairs(self.chipList or {}) do
						GameTooltip:AddLine("- " .. chip[1], 1, 0.82, 0)
					end
					if self.below then
						GameTooltip:AddLine((L["%s's own row is above this one, so it sets its parts first: move " ..
							"this one above it."]):format(RowInfo(self.below).label), 1, 0.55, 0.1, true)
					end
					GameTooltip:AddLine(L["Click to show or hide its settings."], 0.6, 0.6, 0.6)
					GameTooltip:Show()
				end)
				row:SetScript("OnLeave", function()
					GameTooltip:Hide()
					if preview.Hover then preview:Hover(nil) end
				end)
				row:HookScript("OnEnter", function()
					if preview.Hover then preview:Hover(kind) end
				end)

				-- Its drawer's button, and (every row but Default's own) a button
				-- to take it off.
				row.toggle = Place(CreateFrame("Button", nil, row), ROW_W - 44)
				row.toggle:SetSize(14, 14)
				row.toggle:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
				row.toggle:SetScript("OnClick", function() Toggle(kind) end)
				Tooltip(row.toggle, L["Show or hide this row's settings."])
				-- (Not shown: clicking the row opens and closes it. Kept, the grid's
				-- Refresh still sets its +/-.)
				row.toggle:Hide()
				if kind ~= "others" then
					-- (Copy: two squares, one over the other, drawn here, where the +/- was.)
					local copy = Place(CreateFrame("Button", nil, row), ROW_W - 44)
					copy:SetSize(16, 16)
					-- (Back one first, each its edge then its middle, so the front
					-- one's covers the back one's.)
					for i, square in ipairs({ { 0, 5 }, { 5, 0 } }) do
						local x, y = square[1], square[2]
						local edge = copy:CreateTexture(nil, "ARTWORK", nil, i * 2 - 2)
						edge:SetSize(11, 11)
						edge:SetPoint("TOPLEFT", x, -y)
						edge:SetColorTexture(1, 0.82, 0, 1)
						local inside = copy:CreateTexture(nil, "ARTWORK", nil, i * 2 - 1)
						inside:SetSize(7, 7)
						inside:SetPoint("TOPLEFT", x + 2, -y - 2)
						inside:SetColorTexture(0.1, 0.1, 0.1, 1)
					end
					copy:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
					Tooltip(copy, L["Copy this row."])
					copy:SetScript("OnClick", function() CopyRow(kind) end)
					row.copyB = copy
					copy.Refresh = function(self)
						local base, reaction, _, distance = ns.MarkRowBase(kind)
						local free = FreeRow(base, reaction, distance) ~= nil
						self:SetEnabled(free)
						self:SetAlpha(free and 1 or 0.35)
					end
					controls[#controls + 1] = copy
					local remove = Place(CreateFrame("Button", nil, row), ROW_W - 22)
					remove:SetSize(16, 16)
					remove:SetNormalTexture("Interface\\Buttons\\UI-StopButton")
					remove:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
					Tooltip(remove, L["Remove this row."])
					remove:SetScript("OnClick", function() RemoveRow(kind) end)
					row.removeB = remove
				end

				-- The drawer: Name (your own), Row (its kind, Who and Distance),
				-- Mark (style, color, movement; size and opacity at the end),
				-- Plate (color and the parts it colors; size and opacity at the
				-- end) and When. Default's own no Row: it's always there. Page
				-- search finding something in it opens it (openSection).
				-- (Plate's line named Look: its color, and Custom's Look panel.)
				-- (Mark and Look: the row's editor under these since the mock, 2026-11-25. Their
				-- old controls are still made, kept out of sight: At below.)
				local LINES = { "Name", "Row", "When" }
				if kind == "others" then table.remove(LINES, 2) end
				local LINE_NAMES = { Row = L["Row"], Name = L["Name"], Mark = L["Mark"], Plate = L["Look"],
					When = L["When"] }
				local lineAt = {}
				for i, line in ipairs(LINES) do lineAt[line] = i end
				local drawer = CreateFrame("Frame", nil, grid)
				local DRAWER_W = ROW_W - DRAWER_X
				drawer:SetSize(DRAWER_W, LINE_H * #LINES + 8)
				drawer:Hide()
				drawers[kind] = drawer
				-- (Copy and Remove in its drawer, at its Name line's end: the mock's rows carry
				-- no icons, 2026-11-25.)
				for i, b in ipairs({ row.copyB or false, row.removeB or false }) do
					if b then
						b:SetParent(drawer)
						b:ClearAllPoints()
						b:SetPoint("TOPRIGHT", drawer, "TOPRIGHT", -8 - (2 - i) * 24, -6)
					end
				end
				drawer.openSection = function()
					opened[kind] = true
					grid:Refresh()
				end
				local drawerBack = drawer:CreateTexture(nil, "BACKGROUND")
				drawerBack:SetAllPoints()
				drawerBack:SetColorTexture(0, 0, 0, 0.3)
				-- (Look C: the open row's drawer a rounded card of its own, darker than the rows.)
				if ns.LOOK_C and ns.RoundBox then
					drawerBack:Hide()
					ns.RoundBox(drawer, ns.LOOK_C.GROUND, ns.LOOK_C.EDGE, 8)
				end
				local function At(line, control, x, dy)
					if not lineAt[line] then
						-- (a line gone to the row's editor: its control kept out of sight)
						if not grid.sink then
							grid.sink = CreateFrame("Frame", nil, grid)
							grid.sink:Hide()
						end
						control:SetParent(grid.sink)
						control:ClearAllPoints()
						control:SetPoint("TOPLEFT", grid.sink, "TOPLEFT")
						-- (/cine find on its setting: the row's drawer opened and
						-- glowing, its editor holding the setting now. It glowed
						-- this hidden control: /cine find aggroMarkAlpha, the
						-- findcheck sweep 2026-12-10. One table a control, made once.)
						control.searchEdges = { top = drawer, bottom = drawer, left = drawer, right = drawer }
						return control
					end
					control:SetPoint("LEFT", drawer, "TOPLEFT", x, -4 - LINE_H * (lineAt[line] - 0.5) + (dy or 0))
					return control
				end
				for _, line in ipairs(LINES) do
					local label = At(line, Label(drawer, "GameFontNormalSmall", LINE_NAMES[line]), 6)
					label.searchSkip = true
					-- (Look's the plate's too: the Plate column's color.)
					local tone = COLUMN_COLORS[line] or (line == "Look" and COLUMN_COLORS.Plate)
					if tone then label:SetTextColor(unpack(tone)) end
				end

				-- Look: its own line (grid.BuildLookLine, above: kept out of here, and on
				-- grid, for Lua's 60 upvalues a function).
				grid.BuildLookLine(kind, info, drawer, At, chips)

				-- A color's swatch: its R, G and B settings (keys), the color it
				-- shows (Current), the setting a pick puts on Custom (colorKey),
				-- shown while Visible says.
				local function Swatch(line, x, keys, colorKey, Current, Visible, tip)
					local swatch = At(line, CreateFrame("Button", nil, drawer), x)
					swatch:SetSize(18, 18)
					local swatchBorder = swatch:CreateTexture(nil, "BACKGROUND")
					swatchBorder:SetAllPoints()
					swatchBorder:SetColorTexture(0.6, 0.6, 0.6, 1)
					local swatchColor = swatch:CreateTexture(nil, "ARTWORK")
					swatchColor:SetPoint("TOPLEFT", 2, -2)
					swatchColor:SetPoint("BOTTOMRIGHT", -2, 2)
					Tooltip(swatch, tip)
					swatch.Refresh = function(self)
						local r, g, b = Current()
						swatchColor:SetColorTexture(r, g, b, 1)
						self:SetShown(Visible())
						self:SetEnabled(Shown())
						self:SetAlpha(Shown() and 1 or 0.4)
					end
					controls[#controls + 1] = swatch
					for _, key in ipairs(keys) do RecordKey(content, key) end
					swatch:SetScript("OnClick", function()
						local db = ns.GetDB()
						local r0, g0, b0 = Current()
						OpenColorPicker(r0, g0, b0, function(r, g, b)
							db[keys[1]], db[keys[2]], db[keys[3]] = r, g, b
							if colorKey then db[colorKey] = "custom" end
							Refresh()
							Changed()
						end)
					end)
					return swatch
				end

				-- A percent box at the end of a line (slot 1 the last, 2 before
				-- it), for a row's setting (or its kind's) as a whole percent, low
				-- to high: the mouse wheel steps it by 5, or type one and press
				-- Enter. Its name to its left.
				-- (x: its own place on the line, not its slot's.)
				local function PercentBox(line, slot, key, low, high, name, tip, x)
					local dbKey = MarkKey(kind, key)
					RecordKey(content, dbKey)
					local box = At(line, ns.SkinEditBox(CreateFrame("EditBox", nil, drawer, "InputBoxTemplate")),
						x or DRAWER_W - 60 - (slot - 1) * 100)
					box:SetSize(36, 20)
					box:SetAutoFocus(false)
					box:SetJustifyH("RIGHT")
					box:SetMaxLetters(4)
					box:EnableMouseWheel(true)
					box.searchLabel = info.full .. " " .. name
					box.settingKey = dbKey -- (its id for /cine find)
					local function Now()
						return math.floor((ns.TargetMarkSetting(key, kind) or 1) * 100 + 0.5)
					end
					-- (Just this row's parts drawn again: the whole page's Refresh
					-- on every wheel step hitched the game.)
					local function Set(percent)
						percent = math.max(low, math.min(high, math.floor(percent + 0.5)))
						ns.GetDB()[dbKey] = percent / 100
						-- (Typing in it: the bare number, still to edit.)
						box:SetText(tostring(Now()))
						box.edited = nil
						chips.Refresh()
						preview.Refresh()
						Changed()
					end
					box:SetScript("OnMouseWheel", function(self, delta)
						if self:IsEnabled() then Set(Now() + delta * 5) end
					end)
					box:SetScript("OnEditFocusGained", function(self)
						self:SetText(Now())
						self:HighlightText()
						self.edited = nil
					end)
					-- (Only a number typed in it is saved on leaving it: the wheel's
					-- steps are saved as they come.)
					box:SetScript("OnTextChanged", function(self, typed)
						if typed then self.edited = true end
					end)
					box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
					box:SetScript("OnEscapePressed", function(self)
						self.cancelled = true
						self:ClearFocus()
					end)
					box:SetScript("OnEditFocusLost", function(self)
						local typed = tonumber((self:GetText():gsub("%%", "")))
						if typed and self.edited and not self.cancelled then
							Set(typed)
						end
						self.cancelled, self.edited = nil, nil
						self:SetText(tostring(Now()))
					end)
					box.Refresh = function(self)
						if not self:HasFocus() then self:SetText(tostring(Now())) end
						if Shown() then self:Enable() else self:Disable() end
						self:SetAlpha(Shown() and 1 or 0.5)
					end
					controls[#controls + 1] = box
					Tooltip(box, tip)
					local label = Label(drawer, "GameFontHighlightSmall", name)
					label:SetPoint("RIGHT", box, "LEFT", -6, 0)
					label.searchSkip = true
					-- (The % after the box, the number alone in it.)
					local percent = Label(box, "GameFontHighlightSmall", "%") -- (on the box: hidden with it)
					percent:SetPoint("LEFT", box, "RIGHT", 3, 0)
					percent.searchSkip = true
					return box, label
				end

				-- Name: your own for the row, shown for it on the grid and the
				-- preview (empty: its kind's, greyed in the box).
				local nameBox = At("Name", ns.SkinEditBox(CreateFrame("EditBox", nil, drawer, "InputBoxTemplate")),
					LABEL_W + 6)
				nameBox:SetSize(220, 20)
				nameBox:SetAutoFocus(false)
				nameBox:SetMaxLetters(40)
				nameBox.searchSkip = true
				RecordKey(content, "markNames")
				local nameHint = nameBox:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
				nameHint:SetPoint("LEFT", 2, 0)
				nameHint:SetPoint("RIGHT", -2, 0)
				nameHint:SetJustifyH("LEFT")
				nameHint:SetWordWrap(false)
				local function OwnName()
					local db = ns.GetDB()
					return ns.MarkRowOwnName(db, kind) or ""
				end
				local function SaveName(self)
					local text = self:GetText():match("^%s*(.-)%s*$")
					local db = ns.GetDB()
					db.markNames = db.markNames or {}
					-- (Cleared: "" where a default row has a name of ours, so it stays cleared.)
					db.markNames[kind] = text ~= "" and text or (ns.SMART_ROW_NAMES[kind] and "" or nil)
					row:SetName()
					Changed() -- (the page's preview's caption)
					nameHint:SetShown(text == "" and not self:HasFocus())
				end
				nameBox:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
				nameBox:SetScript("OnEditFocusLost", SaveName)
				nameBox:SetScript("OnEditFocusGained", function() nameHint:Hide() end)
				nameBox:SetScript("OnEscapePressed", function(self)
					self:SetText(OwnName())
					self:ClearFocus()
				end)
				nameBox.Refresh = function(self)
					if self:HasFocus() then return end
					self:SetText(OwnName())
					nameHint:SetText(AutoRowInfo(kind).full)
					nameHint:SetShown(OwnName() == "")
				end
				controls[#controls + 1] = nameBox
				Tooltip(nameBox, L["Your own name for this row; leave empty to use its kind's name."])

				-- Row: another kind, Who or Distance for it, as soon as it's picked
				-- (in its place, its settings with it: RetypeRow).
				if lineAt.Row then
					local pick = PickOf(kind)
					-- (The yards box gone, 2026-11-25: Type and Distance back to
					-- their widths; Distance's 120 holds "Within melee".)
					-- (Kind 130: at 100 "Not your kill" read "Not you...", the user 2026-11-25:
					-- "things are getting cutoff".)
					local kindPick, PlacePicks = PickLine(drawer, pick, { 130, 110, 90, 120 }, function()
						RetypeRow(kind, pick)
						-- (Nothing free to make it: back to its own.)
						local own = PickOf(kind)
						pick.kind, pick.type, pick.who, pick.distance = own.kind, own.type, own.who, own.distance
					end)
					At("Row", kindPick, LABEL_W)
					local placer = CreateFrame("Frame", nil, drawer)
					placer.Refresh = function() PlacePicks() end
					controls[#controls + 1] = placer
				end

				-- Mark: style, color (and its custom color's swatch), movement;
				-- size and opacity at the end.
				local style = At("Mark", Pick(drawer, MarkKey(kind, "Style"), base == "aggro" and AGGRO_STYLES
					or base == "others" and OTHERS_STYLES
					or base == "mouseover" and MOUSEOVER_STYLES or MARK_STYLES, 100), LABEL_W)
				style.searchLabel = info.full .. " " .. L["Style"]
				GreyUnless(style, Shown)
				-- (The rest of the line only with a mark: - has nothing to color,
				-- move or size.)
				local function MarkOn()
					return ns.TargetMarkSetting("Style", kind) ~= "none"
				end
				local function ShownWithMark(control, also)
					local refresh = control.Refresh
					control.Refresh = function(self)
						if refresh then refresh(self) end
						self:SetShown(MarkOn())
						if also then also:SetShown(MarkOn()) end
					end
				end
				local color = At("Mark", Pick(drawer, MarkKey(kind, "Color"), base == "aggro" and AGGRO_COLORS or MARK_COLORS,
					100), LABEL_W + 106)
				color.searchLabel = info.full .. " " .. L["Color"]
				Tooltip(color, L["The mark's color."])
				GreyUnless(color, Shown)
				-- (An aggro row on Your target's: your target's color, to start a custom one from.)
				local function MarkColour()
					if base == "aggro" and ns.TargetMarkOwn("Color", kind) == "same" and ns.TargetArrowColour then
						return ns.TargetArrowColour(nil, "target")
					end
					return ns.TargetMarkOwn("R", kind) or 1, ns.TargetMarkOwn("G", kind) or 1,
						ns.TargetMarkOwn("B", kind) or 1
				end
				Swatch("Mark", LABEL_W + 212, { MarkKey(kind, "R"), MarkKey(kind, "G"), MarkKey(kind, "B") },
					MarkKey(kind, "Color"), MarkColour, function() return MarkOn() and ns.TargetMarkOwn("Color", kind) == "custom" end,
					L["Click to choose the mark's custom color."])
				local bobKey = MarkKey(kind, "Bob")
				RecordKey(content, bobKey)
				local moving = At("Mark", Check(drawer, bobKey, L["Moving"],
					L["Makes the mark move or pulse."], function(value)
						ns.GetDB()[bobKey] = value
						Changed()
					end), LABEL_W + 234)
				moving.searchLabel = info.full .. " " .. L["Moving"]
				GreyUnless(moving, Shown)
				ShownWithMark(color)
				ShownWithMark(moving)
				ShownWithMark(PercentBox("Mark", 2, "Size", 50, 200, L["Size"], L["The mark's size."]))
				ShownWithMark(PercentBox("Mark", 1, "Opacity", 0, 100, L["Opacity"],
					L["The mark's own opacity (the plate's is on the Plate line)."]))

				-- Plate: its color (- for the next row's, the game's, the mark's,
				-- or its own) and the parts it colors; size (retail) and opacity
				-- at the end. An aggro row's first: Your target's (AlsoSame), your
				-- target's color and ticks.
				local sameKey = base == "aggro" and MarkKey(kind, "AlsoSame") or nil
				local plateKey = MarkKey(kind, "PlateColor")
				RecordKey(content, plateKey)
				if sameKey then RecordKey(content, sameKey) end
				local plateChoices = {}
				if sameKey then plateChoices[1] = { value = "target", text = L["Your target's"] } end
				for _, choice in ipairs(PLATE_COLORS) do
					-- (Default's - is the game's look, no row below it: one choice, named so.)
					if base ~= "others" then
						plateChoices[#plateChoices + 1] = choice
					elseif choice.value == "-" then
						plateChoices[#plateChoices + 1] = { value = "-", text = L["The game's"] }
					elseif choice.value ~= "game" then
						plateChoices[#plateChoices + 1] = choice
					end
				end
				local function PlateHow()
					if sameKey and ns.TargetMarkOwn("AlsoSame", kind) then return "target" end
					local how = ns.TargetMarkOwn("PlateColor", kind) or "-"
					if base == "others" and how == "game" then return "-" end
					return how
				end
				local plateColor = At("Plate", Choice(drawer, 100, function() return plateChoices end, PlateHow,
					function(value)
						local db = ns.GetDB()
						if sameKey then db[sameKey] = value == "target" end
						if value ~= "target" then db[plateKey] = value end
						-- (A color with no part ticked colors nothing: Bar ticked
						-- for it, so the plate and the previews show it.)
						if value ~= "-" and value ~= "game" then
							local any = false
							for _, part in ipairs(ALSO_PARTS) do
								if (not part.targetOnly or base == "target" or base == "aggro")
									and ns.TargetMarkOwn("Color" .. part[1], kind) then
									any = true
								end
							end
							if not any then db[kind .. "ColorBar"] = true end
						end
						Changed()
					end), LABEL_W)
				plateColor.searchLabel = info.full .. " " .. L["Plate color"]
				Tooltip(plateColor, L["Which color this row gives the plate, and on which parts."])
				GreyUnless(plateColor, Shown)
				-- (Not on the Default row: it paints nothing, 2026-11-16 (PlateParts' PlateHow):
				-- just its Customize, its look.)
				if kind == "others" then
					plateColor:Hide()
					plateColor.Show = plateColor.Hide
				end
				local function Colors()
					local how = PlateHow()
					return how ~= "-" and how ~= "game" and how ~= "target"
				end
				-- (Custom's color: in its Look panel, with the parts: grid.BuildLookLine.)
				-- (Its parts, ticks in one dropdown, closing up to the color with
				-- no swatch beside it.)
				local parts, partTips = {}, {}
				for _, part in ipairs(ALSO_PARTS) do
					if not part.targetOnly or base == "target" or base == "aggro" then
						RecordKey(content, kind .. "Color" .. part[1])
						parts[#parts + 1] = part
						partTips[#partTips + 1] = part[2] .. ": " .. part[3]
					end
				end
				local function PartOn(name)
					return ns.TargetMarkOwn("Color" .. name, kind) and true or false
				end
				local function PartItems()
					local list = {}
					for _, part in ipairs(parts) do list[#list + 1] = { value = part[1], text = ALSO_SHORT[part[1]] } end
					return list
				end
				local function TogglePart(name)
					ns.GetDB()[kind .. "Color" .. name] = not PartOn(name)
					Changed()
					return true
				end
				local partPick = Choice(drawer, 110, PartItems, function() end, TogglePart, {
					Items = PartItems,
					On = PartOn,
					Toggle = TogglePart,
					Text = function()
						local on = {}
						for _, part in ipairs(parts) do
							if PartOn(part[1]) then on[#on + 1] = ALSO_SHORT[part[1]] end
						end
						return #on > 0 and table.concat(on, ", ") or L["None"]
					end,
				})
				Tooltip(partPick, L["Tick the parts of the plate that get its color."] .. "\n\n" .. table.concat(partTips, "\n"))
				GreyUnless(partPick, Shown)
				local placer = CreateFrame("Frame", nil, drawer)
				placer.Refresh = function()
					partPick:ClearAllPoints()
					At("Plate", partPick, LABEL_W + 106)
					partPick:SetShown(kind ~= "others" and Colors() and PlateHow() ~= "custom")
				end
				controls[#controls + 1] = placer
				-- (Width and Height, W and H, the two boxes where one Size was.)
				-- (Just Width on WoW Forever, nothing on Classic Era: ns.plateSizes.)
				local sizes = ns.plateSizes or {}
				if sizes.width then
					local SIZE_TIP = L["Its name, mark and the rest of the plate move with the bar's edges."]
					local _, w = PercentBox("Plate", 2, "PlateWidth", 25, 300, L["Width"],
						L["The health bar's width."] .. " " .. SIZE_TIP .. (sizes.height and ""
							or (" " .. L["A long name is cut short to fit."])), DRAWER_W - 230)
					w:SetText(L["W"])
				end
				if sizes.height then
					local _, h = PercentBox("Plate", 2, "PlateHeight", 50, 300, L["Height"],
						L["The health bar's height."] .. " " .. L["Its name, mark and the rest of the plate move with " ..
						"the bar's edges."])
					h:SetText(L["H"])
				end
				PercentBox("Plate", 1, "Alpha", 0, 100, L["Opacity"], L["The plate's opacity while this row fits it."])

				-- When: as the Standard Frames page's rows.
				local whenKey = kind .. "When"
				RecordKey(content, whenKey)
				local menus, words = { {}, {}, {} }, {}
				for _, word in ipairs(ns.MARK_WHEN_WORDS) do
					local key = whenKey .. word[2]
					RecordKey(content, key)
					words[word[1]] = true
					local group = menus[WHEN_GROUP[word[1]] or 3]
					group[#group + 1] = { WHEN_NAMES[word[1]], function() return ns.GetDB()[key] and true or false end,
						function() ns.GetDB()[key] = not ns.GetDB()[key] end }
				end
				local function WhenChanged()
					Changed()
					chips.Refresh()
				end
				local when = ns.GridRow(ns.GRID_KIT, drawer, 0, WHEN_LAYOUT, {
					band = 1,
					always = { isOn = function() return ns.GetDB()[whenKey] end,
						set = function(value) ns.GetDB()[whenKey] = value end,
						tip = L["This row applies everywhere."] },
					menus = menus,
					rule = { key = function() return whenKey end, label = function() return info.full end, grid = words,
						words = function()
							local ticked = {}
							for _, word in ipairs(ns.MARK_WHEN_WORDS) do
								if ns.GetDB()[whenKey .. word[2]] then ticked[#ticked + 1] = word[1] end
							end
							return ticked
						end,
						apply = function(isAlways, ticked)
							local db = ns.GetDB()
							db[whenKey] = isAlways and true or false
							for _, word in ipairs(ns.MARK_WHEN_WORDS) do
								db[whenKey .. word[2]] = ticked[word[1]] and true or false
							end
						end,
						changed = WhenChanged },
					changed = WhenChanged,
				})
				At("When", when, LABEL_W)
				when:SetBand(1)
				-- (The mock, 2026-11-25: the row's look in Nameplate Style's editor (Mark, Bar,
				-- Colors, Name), its own preview at its left, under Name, Row and When.)
				grid.BuildRowEditor(kind, drawer, DRAWER_W, LINE_H * #LINES + 8)
			end

			-- Adding a row: just a button. The row's an Any unit with its kind's
			-- look (no mark, plate color -) at the end of the grid, its drawer
			-- open to make it what you want (its Row line). With five of those,
			-- the first kind with one free.
			local adding = CreateFrame("Frame", nil, content)
			adding:SetSize(ROW_W, 24)
			stack:Add(adding, "label")
			local add = ns.PanelButton(adding)
			add:SetSize(90, 22)
			add:SetPoint("LEFT", adding, "LEFT", 0, 0)
			add:SetText(L["Add row"])
			Tooltip(add, L["Adds a new row at the end of the list."])
			local function NewRow()
				local id = FreeRow("all")
				for _, kind in ipairs(KINDS) do
					id = id or kind[1] ~= "others" and FreeRow(kind[1])
				end
				return id or nil
			end
			add:SetScript("OnClick", function()
				local id = NewRow()
				if id then AddRow(id, true) end
			end)
			add.Refresh = function(self) self:SetEnabled(NewRow() ~= nil) end
			controls[#controls + 1] = add

			grid:Refresh()

			-- A row's When rule from the Style Studio (its variant's Edit rule): the rule
			-- editor as the row's When cell opens it (GridRows.lua's Target), its ticks
			-- read back where the rule is one of them.
			-- (All rows' Change time, Width and Height: on the editor's Default since 2026-11-25.)
			local WHEN_GRID = {}
			for _, word in ipairs(ns.MARK_WHEN_WORDS) do WHEN_GRID[word[1]] = true end
			function ns.PlateRowEditRule(kind)
				local db = ns.GetDB()
				if not (db and ns.OpenRuleEditor) then return end
				ns.CloseRuleEditor()
				local whenKey = kind .. "When"
				local function RuleNow()
					local text = type(db.frameRules) == "table" and db.frameRules[whenKey]
					return type(text) == "string" and text:find("%S") and text or nil
				end
				local function SetRule(text)
					db.frameRules = db.frameRules or {}
					if text == nil and ns.RULE_DEFAULTS and ns.RULE_DEFAULTS[whenKey] then text = "" end
					db.frameRules[whenKey] = text
				end
				local function Words()
					local ticked = {}
					for _, word in ipairs(ns.MARK_WHEN_WORDS) do
						if db[whenKey .. word[2]] then ticked[#ticked + 1] = word[1] end
					end
					return ticked
				end
				local function Done()
					Refresh()
					Changed()
				end
				local before = RuleNow()
				local start = before or (ns.GridRule and ns.GridRule(db[whenKey] and true or false, Words())) or ""
				ns.OpenRuleEditor({ label = RowInfo(kind).full, grid = WHEN_GRID, key = whenKey,
					Text = function() return start end,
					SetText = function(typed) SetRule(typed) Done() end,
					Close = function(typed)
						if typed:find("%S") and not ns.CompileRule(typed) then
							SetRule(before and ns.CompileRule(before) and before or nil)
							return Done()
						end
						local isAlways, ticked = ns.ReadGridRule(typed, WHEN_GRID)
						if isAlways ~= nil then
							if before or typed ~= start then
								db[whenKey] = isAlways and true or false
								for _, word in ipairs(ns.MARK_WHEN_WORDS) do
									db[whenKey .. word[2]] = ticked[word[1]] and true or false
								end
							end
							SetRule(nil)
						elseif not before and typed == start then
							SetRule(nil)
						else
							SetRule(typed:find("%S") and typed or nil)
						end
						Done()
					end,
					ResetToGrid = function() SetRule(nil) Done() end })
			end

			ns.PageBuildStep(true) -- (made ahead: the next frame from here)
			-- (The game's own Aggro display ticks, held while picked: PlateHealthStyle.lua, the plan
			-- 2026-12-10. Ours above (the Aggro rows) read the threat themselves, so these only add the
			-- game's own marks. Only where the client has the setting.)
			local threatEntry = ns.GamePlateSetting and ns.GamePlateSetting("plateGameThreatFlash")
			if threatEntry and GetCVar(threatEntry.cvar) ~= nil then
				stack:Header(content, _G.UNIT_NAMEPLATES_THREAT_DISPLAY or L["The game's aggro display"])
				-- (The game's value now in its first choice, as the Style tabs' (Recipes.lua's R.GameTick):
				-- read as the list opens.)
				local function GameTick(index)
					return function()
						local on = ns.GamePlateTick and ns.GamePlateTick(threatEntry.cvar, index)
						local game = on == true and L["The game's (on)"] or on == false and L["The game's (off)"] or L["The game's"]
						return { { value = "game", text = game, tip = L["Whatever the game's own Options have."] },
							{ value = "on", text = L["On"] }, { value = "off", text = L["Off"] } }
					end
				end
				local function Applied() if ns.ApplyStyleHolds then ns.ApplyStyleHolds() end Changed() end
				for index, tick in ipairs({
					{ "plateGameThreatProgressive", "UNIT_NAMEPLATES_THREAT_DISPLAY_PROGRESSIVE", L["Progressive"] },
					{ "plateGameThreatFlash", "UNIT_NAMEPLATES_THREAT_DISPLAY_FLASH", L["Flash"] },
					{ "plateGameThreatBar", "UNIT_NAMEPLATES_THREAT_DISPLAY_HEALTHBAR_COLOR", L["Health bar color"] },
				}) do
					local word = _G[tick[2]]
					local drop = Dropdown(content, tick[1], GameTick(index), 160, Applied)
					if drop then
						ns.plateThreatDrops = ns.plateThreatDrops or {} -- (the tests find them here)
						ns.plateThreatDrops[tick[1]] = drop
						drop.inlineName = type(word) == "string" and word ~= "" and word or tick[3]
						stack:Add(drop, "dropdown")
						Tooltip(drop, L["The game's own setting (Options, Nameplates, Aggro display): kept as it is on The game's."])
					end
				end
			end

			-- The two parts on frames of their own, each at the top where Show in
			-- was; the preview (and its spot) on the page, shown with both.
			ns.PageBuildStep(true) -- (made ahead: the next frame from here)
			local point, relative, relPoint, x, y = showHeader:GetPoint(1)
			local hosts = {}
			for i = 1, 2 do
				hosts[i] = CreateFrame("Frame", nil, content)
				hosts[i]:SetSize(1, 1)
				hosts[i]:SetPoint(point, relative, relPoint, x, y)
				-- (Search finding a setting in the other part: its hub icon picked.)
				hosts[i].openSection = function() ns.ShowHubPage("Nameplate Marks") end
			end
			local keep = { [preview] = true, [preview.stackSpot or preview] = true, [preview.popSlot or preview] = true }
			for _, set in ipairs({ { content:GetChildren() }, { content:GetRegions() } }) do
				for _, object in ipairs(set) do
					if not before[object] and not keep[object] and object ~= hosts[1] and object ~= hosts[2] then
						object:SetParent(styleMade[object] and hosts[1] or hosts[2])
					end
				end
			end
			showHeader:ClearAllPoints()
			showHeader:SetPoint("TOPLEFT", hosts[1], "TOPLEFT", 0, 0)
			marksHeader:ClearAllPoints()
			marksHeader:SetPoint("TOPLEFT", hosts[2], "TOPLEFT", 0, 0)
			-- (On the Smart tab the preview goes to the top, where Show in was, and
			-- Smart's part under it: left under the hidden Show in, it sat over
			-- Smart's rows, 2026-11-17. Its column offset from Show in's: the x
			-- of each anchor from its spot up to the Show in header.)
			local spot = preview.stackSpot
			local spotHome = spot and { spot:GetPoint(1) }
			local spotX, each = 0, spot
			for _ = 1, 10 do
				if not each or each == showHeader then break end
				local _, rel, _, ox = each:GetPoint(1)
				spotX, each = spotX + (ox or 0), rel
			end
			if each ~= showHeader then spotX = 0 end
			local onSmart = false
			-- (A part clicked on the stage: on Smart the row's look, the Default tab's editor on the row
			-- the stage shows, as the row's Customize button; on Default its own tab, Studio.lua's Hotspots.)
			if content.plateEditor then
				local editorOf = content.plateEditor
				editorOf.onSpot = function(partId)
					if not onSmart then return editorOf:Pick(partId) end
					ShowPart(1)
					if ns.SetPageSwitchKey and switch then ns.SetPageSwitchKey(content, "handlePlateStyle", switch) end
					editorOf:Pick(partId, previewed)
				end
			end
			-- (Back, as on Nameplates > Style's own views: the grid to its Your own rules, a row's Customize to the grid.)
			local back = CreateFrame("Button", nil, preview) -- (held over the page with it as the grid scrolls)
			back.words = back:CreateFontString(nil, "OVERLAY", "GameFontNormal")
			back.words:SetPoint("LEFT")
			back:SetPoint("TOPLEFT", preview, "TOPLEFT", 14, -8)
			back:SetHeight(24)
			back:SetScript("OnShow", function(self) self:SetFrameLevel(math.min(9900, preview:GetFrameLevel() + 90)) end)
			back:SetScript("OnClick", function()
				if not onSmart then return ShowPart(2) end
				if ns.platePage and ns.platePage.OpenOwn then ns.platePage.OpenOwn() end
			end)
			content.rulesBack = back
			function ShowPart(i)
				onSmart = i == 2
				back.words:SetText("<  " .. (onSmart and L["Your own rules"] or L["Edit rules"]))
				back:SetWidth(back.words:GetStringWidth() + 8)
				if spot and spotHome[2] then
					spot:ClearAllPoints()
					if i == 2 then
						spot:SetPoint("TOPLEFT", relative, relPoint, x + spotX, y)
						hosts[2]:ClearAllPoints()
						hosts[2]:SetPoint("TOPLEFT", spot, "BOTTOMLEFT", -spotX, -12)
					else
						spot:SetPoint(unpack(spotHome))
					end
				end
				-- (The stage on Smart too, the user 2026-12-16: it starts on the Default row and follows the
				-- row picked (preview:Pick); the rows' own previewers in their drawers are gone.)
				if spot then spot:SetShown(true) end
				preview:SetShown(true)
				hosts[1]:SetShown(i == 1)
				hosts[2]:SetShown(i == 2)
				-- (Its intro, the "?": the tab's own.)
				if introHelp then introHelp.liveTip, introHelp.searchNote = INTROS[i], INTROS[i] end
				content.mockTips = content.mockTips or {}
				content.mockTips[i == 1 and "Nameplate Style" or "Nameplate Marks"] = INTROS[i]
				ShowPlateTab(ns.ShowInIndex("plates", "Nameplate Style"))
				-- (The mock's chrome: the title and switch the part's own, Smart Style on Smart.)
				if content.MockSetPage then content.MockSetPage(i == 1 and "Nameplate Style" or "Nameplate Marks") end
				FitContentHeight(content)
			end
			ns.PageBuildStep(true) -- (made ahead: the next frame from here)
			ShowPart(1)

			canvas:SetScript("OnShow", PageShown(function()
				if ns.PlateStudioVariants then ns.PlateStudioVariants() end
				Refresh()
			end, content))
		end
		local MakeStyle = lazyPages.Add(canvas, "Nameplate Marks", MakeBody)
		-- (A hub tile each: Plate Style, and Marks hidden under it (the Style
		-- hub's since 2026-11-17); showIn: the CineMode page's tabs for it.)
		local function Pick(i)
			if MakeStyle("its tab picked") and ShowPart then ShowPart(i) end
			ns.SetPageSwitchKey(content, i == 2 and "plateMarks" or "handlePlateStyle", i == 2 and smartCheck or switch)
		end
		-- (The grid alone since 2026-12-24: the look itself is Plates/PlatePage.lua's; the first part, the
		-- editor, only for a row's Customize.)
		canvas.hubTabs = {
			{ name = "Nameplate Marks", icon = "Interface\\Icons\\Ability_Marksmanship", label = "Smart", own = true,
				tabOf = "Nameplates", switchFrame = smartSwitchFrame, switchLabel = "Smart",
				onSelect = function() Pick(2) end },
		}
		canvas:Hide()
		RegisterSubpage(canvas, "Nameplate Marks", L["Smart Style"])
	end
end

-- Sub-page listing the built-in frames, each with a checkbox to keep it shown.
local RefreshExtras

-- The Advanced Frames page's columns, for the supported addons and the
-- custom frames alike: the name, then Always and the Standard Frames
-- page's columns ({ heading, isOn, list, needs "stay cinematic in combat" }).
local THIRD_PARTY_LABEL_WIDTH = FRAME_LABEL_WIDTH
local THIRD_PARTY_COLUMNS = { { L["Always"] } } -- (its own setting: the frames left alone)
for c = 2, #FRAME_COLUMNS do
	THIRD_PARTY_COLUMNS[c] = FRAME_COLUMNS[c]
end
-- Their rows as the Standard Frames page's: Always, the dropdowns, the roles and Edit (GridRows.lua).
local THIRD_PARTY_LAYOUT = { edit = true }

-- One row of the custom frames list, made as needed: a small X (takes it off
-- the list), the name, and the columns. row.item: { name, picked, kept, added,
-- found, addon }. Placed by the page's Layout, under its addon's header (so
-- the X and name sit a step in, past the header's +).
local function GetExtraRow(index)
	local row = extraRows[index]
	if row then
		return row
	end
	row = CreateFrame("Frame", nil, extrasPanel.box)
	row:SetSize(THIRD_PARTY_LABEL_WIDTH + ns.GridWidth(THIRD_PARTY_LAYOUT), 24)

	row.delete = ns.SkinClose(CreateFrame("Button", nil, row, "UIPanelCloseButton"))
	row.delete:SetSize(22, 22)
	row.delete:SetPoint("LEFT", 14, 0)
	Tooltip(row.delete, L["Removes this frame from the list."])
	row.delete:SetScript("OnClick", function()
		local item = row.item
		if item.picked then
			ns.DropPickedFrame(item.name)
		else
			ns.ForgetExtraFrame(item.name)
		end
		RefreshExtras()
	end)

	row.text = Label(row, "GameFontHighlight")
	row.text:SetPoint("LEFT", 38, 0)
	row.text:SetWidth(THIRD_PARTY_LABEL_WIDTH - 42 - ns.GRID_DOT_ROOM)
	row.text:SetWordWrap(false)
	-- (Hovering the name: what it is, and for a found one, why it's there.)
	row.hover = CreateFrame("Frame", nil, row)
	row.hover:SetAllPoints(row.text)
	row.hover:EnableMouse(true)
	row.hover.fullLabel = row.text -- (its full name over the tip while cut short)

	-- Its settings: Always (left alone), the Standard Frames page's lists,
	-- its roles and rule, all by its key (the row's reused for other frames).
	-- A picked frame has none yet; one kept up from the built-in list, just Always.
	local function Key() return row.item and "extra:" .. row.item.name end
	local function SetKept(value) ns.SetFrameKept(row.item.name, value) end
	local parts = ns.ListRowParts(Key, THIRD_PARTY_COLUMNS, nil, SetKept)
	row.grid = ns.GridRow(ns.GRID_KIT, row, THIRD_PARTY_LABEL_WIDTH, THIRD_PARTY_LAYOUT, {
		band = index, dot = true,
		enabled = function() return not row.unloaded end, -- (greyed on the Not running tab)
		always = { isOn = function() return row.item and row.item.kept end, set = SetKept,
			tip = L["Keeps this frame shown the whole time in CineMode."] },
		menus = parts.menus,
		rule = { key = Key, label = function() return row.item and row.item.name or "" end, grid = parts.grid,
			words = parts.words, apply = parts.apply },
		cells = function()
			local item = row.item
			if not item or item.picked then return "none" end
			return item.added and "full" or "always"
		end,
		changed = function() RefreshExtras() end,
	})
	row.grid:SetPoint("LEFT", row, "LEFT", THIRD_PARTY_LABEL_WIDTH, 0)
	extraRows[index] = row
	return row
end

RefreshExtras = function()
	local faded, ignored = ns.GetExtraFrames()
	local db = ns.GetDB()
	local items = {}
	-- Frames add mode has picked so far, at the top while it's on (/cine add
	-- mode's: Hover Find's are on the Find frames list).
	if not ns.addModeToList then
		for _, name in ipairs(ns.GetPickedFrames()) do items[#items + 1] = { name = name, picked = true } end
	end
	-- Faded ones and ones kept up (/cine keep, or Always ticked: added ones and
	-- built-in ones), in one order by name: ticking Always doesn't move a row.
	local listed = {}
	for _, name in ipairs(faded) do listed[#listed + 1] = { name = name, added = true } end
	for _, name in ipairs(ignored) do
		listed[#listed + 1] = { name = name, kept = true, added = db.extraFrames[name] or false }
	end
	table.sort(listed, function(a, b) return a.name:lower() < b.name:lower() end)
	for _, item in ipairs(listed) do items[#items + 1] = item end

	for i, item in ipairs(items) do
		local row = GetExtraRow(i)
		row.item = item
		local known = db.foundFrames[item.name]
		item.found = known ~= nil and not known.dismissed
		item.addon = ns.FrameAddon(item.name)
		-- (A built-in frame kept up has its rows on the Standard Frames page.)
		if not item.picked and item.added then
			local key = "extra:" .. item.name
			-- (For the page's Reset: just these rows of the shared lists, and its rule.)
			for c = 2, #THIRD_PARTY_COLUMNS do
				RecordKey(extrasPanel, THIRD_PARTY_COLUMNS[c][3])
				RecordRow(extrasPanel, THIRD_PARTY_COLUMNS[c][3], key, L["Custom frames"])
			end
			for _, list in ipairs({ "calmShow", "frameRules" }) do
				RecordKey(extrasPanel, list)
				RecordRow(extrasPanel, list, key, L["Custom frames"])
			end
		end
		row.grid:Refresh()
		-- (An addon's unnamed frames: one row, "@<addon>".)
		local unnamed = item.name:sub(1, #ns.UNNAMED_PREFIX) == ns.UNNAMED_PREFIX
		local label = unnamed and L["Its unnamed frames"] or item.name
		if item.picked then
			row.text:SetText("|cffffd100" .. label .. "|r |cff808080(" .. L["picked"] .. ")|r")
		elseif item.added then
			row.text:SetText(label .. " |cffd9b35a(" .. L["added"] .. ")|r")
		else
			row.text:SetText(label)
		end
		local tip = unnamed and L["Frames with no name that %s made."]:format(item.addon) or item.name
		-- (Added from the Find frames tab with a guess: the row it follows.)
		local follow = item.found and ns.RowLabel(known.follow)
		if follow then
			tip = tip .. "\n\n" .. L["It follows the HUD row of the game's %s until you give it its own."]:format(follow)
		end
		Tooltip(row.hover, tip)
	end
	extrasPanel.extraCount = #items
	extrasPanel.Layout()
	FitContentHeight(extrasPanel)
end

-- Sub-page: other addons' frames. The addons faded out of the box (a switch
-- for each one installed; the rest listed), then frames beyond the built-in
-- list, faded with /cine add.
-- A tab as a container (the user's rule, 2026-11-17): a switch of its own
-- over everything on its frame (host), under the page's switch (pageKey):
-- right-clicking the tab flips it; off, all on it is greyed and its
-- settings read off (ns.Setting, ns.PageOn and ns.StyleOn walk up through
-- it: each setting on the frame hung under it, MapTabContainer). key: a
-- stable name, saved per profile ("tabOn:<page id>:<tab>"), on to start.
-- A tab that already has a switch of its own (flip, onRightClick) keeps it.
-- (On ns: this file's main chunk is near Lua's 200 locals.)
ns.tabContainers = {}
ns.tabSwitchHooks = {}
function ns.TabContainer(tab, host, key, pageKey)
	if not (tab and host and key and tab.SetFlip) or tab.flipKey or tab.canFlip or pageSwitches[host] then return end
	if ns.DEFAULTS[key] == nil then ns.DEFAULTS[key] = true end
	local db = ns.GetDB()
	if db and db[key] == nil then db[key] = ns.DEFAULTS[key] end -- (a tab starting off: Heal Vision's Nameplates)
	-- (A page whose settings are written once, not read as they're used
	-- (Graphics+'s game settings), says so in ns.tabSwitchHooks[prefix]: run
	-- as a tab of its flips. Audit 2026-11-22: its tabs did nothing.)
	PageSwitch(host, key, L["Enable Page"], L["Turns everything on this tab on or off."], host, function(value)
		for prefix, fn in pairs(ns.tabSwitchHooks) do
			if key:sub(1, #prefix) == prefix then fn(value) end
		end
	end)
	if pageKey then ns.SetPageMaster({ key }, pageKey) end
	ns.tabContainers[#ns.tabContainers + 1] = { host = host, key = key, pageKey = pageKey }
	tab.containerHost = host -- (/cine debug sweep: off, all on it reads off)
	tab:SetFlip(key)
	-- (Its settings hung under it once its page is built: next frame, once.)
	if not ns.tabMapPending then
		ns.tabMapPending = true
		C_Timer.After(0, function()
			ns.tabMapPending = nil
			ns.MapTabContainers()
		end)
	end
end
-- Each container's settings (on its frame now: pages adopt theirs late) hung
-- under its switch, but for one already under another tree's switch (an
-- icon's tab's, a tab's own): left as it is.
function ns.MapTabContainers()
	for _, each in ipairs(ns.tabContainers) do
		-- (Its page's switch, where its tabs weren't placed from it: the one on
		-- the frame it's on, made by now.)
		if not ns.PageSwitchOf(each.key) then
			local page = pageSwitches[each.host:GetParent() or false]
			if page and page.key and page.key ~= each.key then ns.SetPageMaster({ each.key }, page.key) end
		end
		-- (The switches over it, up to the top: a setting under any of them is
		-- on its page, so it goes under the tab now. One under another tree's
		-- (an icon's other tab's) stays.)
		local above, step = {}, ns.PageSwitchOf(each.key)
		for _ = 1, 10 do
			if not step then break end
			above[step] = true
			step = ns.PageSwitchOf(step)
		end
		local function Link(key)
			if type(key) == "string" and key ~= each.key then
				local now = ns.PageSwitchOf(key)
				if now == nil or above[now] then ns.SetPageMaster({ key }, each.key) end
			end
		end
		local function Walk(frame, depth)
			if depth > 30 or (frame.ownTree and frame ~= each.host) then return end
			Link(frame.settingKey)
			if frame.linksTicks == true then
				for _, tick in ipairs(frame.searchKeys) do Link(tick.key) end
			end
			for _, child in ipairs({ frame:GetChildren() }) do Walk(child, depth + 1) end
		end
		Walk(each.host, 0)
	end
end

-- Folder tabs inside a page, under anchor (its switch), as the Cooldown
-- Manager's and Swing Timer's: list { label, tip } each. Each tab's
-- settings go on a frame of its own (hosts[i]: build them there), one shown
-- at a time (1 by 1: one with no height draws none of it); search still
-- finds them, and a match opens their tab (ShowMatch's openSection). The tab
-- last picked is kept (SectionState, id). linksTab: the tab that's the
-- page's Addon Frame Links (groupKey's, FrameLinks.lua), made here on its
-- frame without its band; a jump to it from elsewhere opens the tab.
-- adoptTab: for a page built as before, straight on content: what's made on
-- content after this call goes onto that tab's frame once Adopt(oldAnchor)
-- is called at the page's end (what was placed under oldAnchor, the page's
-- switch, then sits at the tab's top), and again as the page shows (rows a
-- page makes later).
-- onPick(i): after a tab's picked, before the page's height is fitted.
-- hidden: the tabs not drawn, picked by Pick(i) from elsewhere (folder
-- tabs over the page's title: the Unit Frames page's), the hosts at once
-- under anchor.
-- Gives the hosts, Pick(i), Shown() for the page's OnShow, Adopt, the links
-- section (linksTab's), and the panel and tab frames (to hide the row).
-- (On ns: this file's main chunk is near Lua's 200 locals.)
function ns.PageTabsBelow(content, anchor, list, id, linksTab, groupKey, adoptTab, onPick, hidden)
	-- (list.stateId: where its open tab is kept, when two pages share a switch prefix: the Controls page's
	-- tabs keep the Shoulder Cam page's names, 2026-12-22.)
	local picked = { id = list.stateId or id, open = 1 }
	local Pick
	-- (maxWidth 570: a row longer than the page, Shoulder Cam's seven tabs in French or Russian, takes
	-- its tabs' padding in first, 2026-12-16, rather than run past the page's edge.)
	local panel, tabFrames, ShowTab, base = ns.FolderTabs(content, list, function(i) Pick(i) end, nil, 570)
	-- (8 left of the page's margin: the box's edge out past the settings 8 in, which sit where they did.)
	base:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", hidden and 0 or -8, hidden and 0 or -(ns.FOLDER_TAB_HEIGHT + 14))
	panel:SetPoint("TOPLEFT", base)
	panel:SetPoint("RIGHT", content, "RIGHT", 0, 0)
	panel:SetHeight(1) -- (just its top edge, a line under the tabs, until the tab's sized)
	-- (A framed box round the tab's settings, 2026-12-16, the user: "box everywhere". The panel is as
	-- tall as the picked tab's settings, 14 above and 12 under; a page that sets the panel's height
	-- itself (the Cooldown Manager's grid, Camera's sections) keeps it: panel.sized. Worked out when a
	-- tab is picked and with every FitContentHeight, never per frame.)
	local hosts = {}
	local PanelHeight, current = panel.SetHeight, 1
	panel.SetHeight = function(self, height)
		self.sized = true
		PanelHeight(self, height)
	end
	local function FitBox()
		if panel.sized or hidden or not panel:IsVisible() then return end
		local host = hosts[current]
		local depth = host and ContentDepth(host)
		if depth and depth > 0 then
			local height = math.ceil(depth) + 14 + 12
			if math.abs((panel:GetHeight() or 0) - height) > 0.5 then PanelHeight(panel, height) end
		end
	end
	content.boxFits = content.boxFits or {}
	content.boxFits[#content.boxFits + 1] = FitBox
	if hidden then
		panel:Hide()
		for _, tab in ipairs(tabFrames) do
			tab:Hide()
			tab.Show = tab.Hide
		end
	end
	for i = 1, #list do
		local host = CreateFrame("Frame", nil, content)
		host:SetSize(1, 1)
		host:SetPoint("TOPLEFT", base, "TOPLEFT", hidden and 0 or 8, -14) -- (8 in from the box's left edge)
		host.recordAs = content -- (its settings are the page's: its Reset puts them back)
		host.searchAlways = true
		host.openSection = function() Pick(i) end
		hosts[i] = host
	end
	local links
	if linksTab then
		links = ns.BuildLinkSection(content, hosts[linksTab], groupKey, true)
		links.frame:SetParent(hosts[linksTab])
		local open = links.body.openSection
		links.body.openSection = function()
			Pick(linksTab)
			open()
		end
		ns.RegisterLinkSection(groupKey, links.frame, links.body.openSection)
	end
	-- (What's on content now stays there: the title, the switch, the tabs.)
	local before = {}
	if adoptTab then
		for _, object in ipairs({ content:GetChildren() }) do before[object] = true end
		for _, object in ipairs({ content:GetRegions() }) do before[object] = true end
	end
	local function Adopt(oldAnchor)
		if not adoptTab then return end
		local host = hosts[adoptTab]
		for _, set in ipairs({ { content:GetChildren() }, { content:GetRegions() } }) do
			for _, object in ipairs(set) do
				-- (noAdopt: one that stays on the page, a popped preview's slot)
				if not before[object] and not object.noAdopt then
					before[object] = true
					object:SetParent(host)
					-- (Placed under the switch: at the tab's top instead, its
					-- other points as they were.)
					local points, moved = {}, false
					for n = 1, (oldAnchor and ns.NumPoints(object) or 0) do
						points[n] = { object:GetPoint(n) }
						if points[n][2] == oldAnchor then moved = true end
					end
					if moved then
						object:ClearAllPoints()
						for _, point in ipairs(points) do
							if point[2] == oldAnchor then
								object:SetPoint(point[1], host, "TOPLEFT", point[4] or 0, 0)
							else
								object:SetPoint(point[1], point[2] or content, point[3], point[4], point[5])
							end
						end
					end
				end
			end
		end
	end
	function Pick(i)
		if not hosts[i] then i = 1 end
		SectionState.Save(picked, i)
		ShowTab(i)
		current = i
		for n, host in ipairs(hosts) do host:SetShown(n == i) end
		if links and i == linksTab then links.Show() end
		if onPick then onPick(i) end
		if ns.PadRescan then ns.PadRescan() end -- (the cursor's list, Skin.lua)
		FitContentHeight(content)
		C_Timer.After(0, function() FitContentHeight(content) end)
	end
	-- (Its first tab picked as the left list opens its page: ns.OpenFirstTabs, the user
	-- 2026-12-11: Shoulder Cam's line opened Head sway, the tab last open. Not a row the
	-- icons pick (hidden): their part is the icon's. Made once per row, at its page's making.)
	if not hidden then
		content.firstTabs = content.firstTabs or {}
		content.firstTabs[#content.firstTabs + 1] = function() Pick(1) end
	end
	-- (Every tab a container: its own switch over all on its frame, under the
	-- page's (anchor's, its switch), 2026-11-17. Its settings mapped under it
	-- once they're on it: after Adopt, and as the page shows.)
	local pageKey = type(anchor) == "table" and type(anchor.settingKey) == "string" and anchor.settingKey or nil
	-- (Not where its tabs aren't drawn, the parts picked by icons: those
	-- parts have their switches, Health & Resources', the Minimap's.)
	for i, tab in ipairs((id and not hidden) and tabFrames or {}) do
		-- (noSwitch: a tab with no settings of its own, Settings > Unloaded)
		-- (switchId: its switch's own name in place of its place, so a tab put
		-- in before others leaves their saved switches as they were: the
		-- Shoulder Cam's Turning tab, 2026-12-09.)
		if not list[i].noSwitch then
			ns.TabContainer(tab, hosts[i], ("tabOn:%s:%s"):format(id, tostring(list[i].switchId or i)), pageKey)
		end
	end
	local adopt = Adopt
	Adopt = function(...)
		adopt(...)
		ns.MapTabContainers()
	end
	C_Timer.After(0, ns.MapTabContainers)
	local function Shown()
		Adopt()
		SectionState.Restore(picked)
		Pick(tonumber(picked.open) or 1)
	end
	return hosts, Pick, Shown, Adopt, links, panel, tabFrames
end

-- A part's Load button (Modules.lua: Visions, Cameras, Style, Atmosphere,
-- Quality of Life): one plain button, the same on every part's General page
-- and on Settings > Unloaded (the user, 2026-12-06: "the load button is not
-- standard at all... one clean button all the same"; a box till then, by the
-- switch on one page, on the tab row on another, twice on a third). Its
-- words say what a click does: "Unload Visions", "Load Visions", or "Undo"
-- while a click waits for a reload. From the next reload a part left out
-- runs none of its code. The account's, as the game's AddOns list is: no
-- profile has it (no page Reset or settings sweep flips it). A click asks
-- to reload (Forever: a secure Reload over the popup's button), one popup
-- for every part changed (the user, 2026-11-22: not one each).
-- Cost: a click, or the page shown: a few SetText calls, no tables.
do
	local PART_NAMES = { visions = "Visions", cameras = "Cameras", style = "Style",
		atmosphere = "Atmosphere", qol = "Quality of Life" }
	-- Its words, width and tooltip as the part stands now.
	-- (short: its name is beside it; inMenu: a page menu's entry, where "Undo" alone wouldn't say of what.)
	function ns.LoadWords(part, short, inMenu)
		local wanted, loaded = ns.ModuleWanted(part), ns.ModuleLoaded(part)
		local name = L[PART_NAMES[part] or part]
		if wanted ~= loaded then
			return inMenu and loaded and L["Undo unload"] or L["Undo"], L["Takes effect after a reload."]
		elseif loaded then
			return L["Unload %s"]:format(name), L["From the next reload, none of it runs and its pages are gone."]
		end
		return short and L["Load"] or L["Load %s"]:format(name), L["Brings it back after a reload."]
	end
	-- A click: the part in or out from the next reload, and every part whose
	-- choice differs from what's loaded now asked about in one question (the
	-- same box a profile pick shows, Modules.lua).
	function ns.FlipLoadPart(part)
		ns.SetModuleWanted(part, not ns.ModuleWanted(part))
		ns.AskModulesReload()
		if ns.PaintPageSwitches then ns.PaintPageSwitches() end
	end
	function ns.PaintLoadButton(button)
		local part = button.part
		if not part then return end
		button.wanted = ns.ModuleWanted(part) -- (the tests')
		local text, tip = ns.LoadWords(part, button.short)
		button:SetText(text)
		button.tip = tip
		local words = button:GetFontString()
		local width = words and tonumber(words:GetUnboundedStringWidth()) or 80
		button:SetWidth(math.max(button.minWidth or 0, math.ceil(width) + 24))
	end
	-- A new Load button on parent (part: set now, or later by its painter).
	function ns.MakeLoadButton(parent, part)
		local button = ns.PanelButton(parent)
		button:SetHeight(22)
		button.searchSkip = true
		button.part = part
		button:SetScript("OnClick", function(self)
			if not self.part then return end
			ns.FlipLoadPart(self.part)
			ns.PaintLoadButton(self)
			if self.onPaint then self.onPaint() end
		end)
		button:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
			GameTooltip:SetText(self:GetText() or "", 1, 0.82, 0)
			if self.tip then GameTooltip:AddLine(self.tip, 1, 1, 1, true) end
			GameTooltip:Show()
		end)
		button:SetScript("OnLeave", function() GameTooltip:Hide() end)
		if part then ns.PaintLoadButton(button) end
		return button
	end
end

-- Marks a page as its part's General page: "Unload <part>" in its page menu
-- (menu.MakePageBar's dots).
function ns.LoadPartButton(content, part)
	content.loadPart = part
end

-- The parts left out now, in ns.PART_HUBS' order: { part, hub, what }
-- (what: its one line, its tooltip on Settings > Left out).
function ns.UnloadedParts()
	local WHAT = {
		visions = "Effects that play over the world when something happens.",
		style = "How the whole interface looks.",
		atmosphere = "How the world looks and sounds in CineMode.",
		cameras = "The camera coming alive.",
		qol = "Helpers for windows, gear, chat, fishing and your class, and the wheels.",
	}
	local list = {}
	for _, each in ipairs(ns.PART_HUBS) do
		if not ns.ModuleLoaded(each.part) then
			list[#list + 1] = { part = each.part, hub = each.hub, what = L[WHAT[each.part]] }
		end
	end
	return list
end

-- A hub's pages as cards (StylePages.lua's ns.MakeCardList), each band's
-- under its name: the Cinematic page's hub tabs, every hub's General page
-- (the Interface hub's too) and every band's General page, one look since
-- 2026-12-06 (the user: "i want a unified style"). Each card: its page's
-- name and picture, its intro's first line, a dot for its switch (on or
-- off) and its tabs as chips; a click opens it. own: the page they're on,
-- left out; dev pages too. Pages in no band first, under no heading. A band
-- with a page of its own (ns.bandPages) has Open » at its heading's right;
-- the Style hub's groups in a band (page.sub) under smaller headings. Made
-- once (frames are never freed): holder.Refresh() paints the dots, the
-- headings and opts.control's as the switches are now, for the page's
-- OnShow. opts: only: one band's pages alone (a band's page; the Camera
-- hub's, split over its General and Advanced tabs, 2026-12-06), sub: one
-- group of that band's; title: the first heading instead of the band's
-- ("": none); here: the band page shown (no Open » to itself); control:
-- MakeCardList's (the Cinematic page's Off, CineMode, Always), its
-- frame's Paint(state) called on Refresh; first: the hub's own General page
-- among them (own nil), by the hub's name; key: kept under that in
-- ns.hubCardsMade, else "<hub>" or "<hub>:<band>[/<sub>]". Nil with no pages.
-- Cost: one HubPageStates (or HubOverview) walk of the hub's pages per
-- Refresh, a page's show; no tables per card after it's made.
-- (On ns: this file's main chunk is near Lua's 200 locals. In a block, so its
-- tables are no locals of the chunk's.)
do
	-- (The Interface hub's icons are the HUD page's sections: their chips
	-- their Show in list's tabs, their notes its first tab's tip, as the HUD
	-- page's cards had them, 2026-11-16.)
	-- (Only the Cooldown Manager's since 2026-12-26: every other is one page, no tabs, UI/ShowPages.lua.)
	local HUD_TABS = { ["HUD:cdm"] = "cdm" }
	local HUD_NOTES = { ["HUD:interface"] = "When the XP bar, bags, micro menu and similar frames show.",
		["Combat Text Style"] = "How the damage and healing numbers over heads look." }
	-- A hub's pages as cards see them, in order: { name, label, icon, intro,
	-- band, sub, hasSwitch, on, held, fixed, dev } each; the Interface hub's
	-- from its icons (ns.HubOverview), every other's from its pages.
	-- Second, the hub's name as shown.
	-- (Loaded's own parts, its canvas.hubTabs: chips on the Loaded card, no
	-- cards, as in the Addons hub before it was the Interface hub's band,
	-- 2026-12-09. Icons there, lines in the left list.)
	local CHIP_ONLY = { ["Addon Find Frames"] = true, ["Addon Scan Frames"] = true, ["Addon Loaded"] = true, ["Addon Not Running"] = true, ["Addon Support Files"] = true }
	function ns.HubCardPages(hubName)
		if hubName ~= "UI Manager" then return ns.HubPageStates(hubName) end
		local icons, label = ns.HubOverview(hubName)
		if not icons then return end
		local list = {}
		for _, icon in ipairs(icons) do
			if not CHIP_ONLY[icon.name] then
				list[#list + 1] = { name = icon.name, label = icon.label, icon = icon.icon, intro = icon.intro,
					section = icon.band, hasSwitch = icon.hasSwitch, on = icon.on, held = icon.held, fixed = icon.fixed,
					dev = icon.dev }
			end
		end
		return list, label
	end
	-- (cardOf: the hub's pages that are cards. An own tab that's one of them
	-- is no chip: Menus & Info's own tabs are the Interface hub's other icons,
	-- each a card somewhere in the hub; Loaded's three are cards nowhere.)
	local function TabsOf(hubName, name, cardOf)
		-- (Loaded's row has no chips since 2026-12-17, the user; its parts stay in the left list.)
		if hubName == "UI Manager" and name == "Advanced Frames" then return {} end
		local key = hubName == "UI Manager" and HUD_TABS[name]
		if not key then
			local list = ns.HubTabsOf(hubName, name, true)
			for _, tab in ipairs(list) do
				if tab.own and cardOf[tab[2]] then tab.own = nil end
			end
			return list
		end
		local chips = {}
		for i, tab in ipairs(ns.ShowInTabs(key)) do
			if i > 1 then chips[#chips + 1] = { tab[1], tab[2] } end
		end
		return chips
	end
	local function NoteOf(hubName, page)
		local key = hubName == "UI Manager" and HUD_TABS[page.name]
		local note = hubName == "UI Manager" and HUD_NOTES[page.name] and L[HUD_NOTES[page.name]]
		if not note and key then
			local first = ns.ShowInTabs(key)[1]
			note = first and first[3]
		end
		note = note or page.intro
		return note and note:match("^(.-[%.%!%?])%s") or note or ""
	end
	-- A hub's pages for its list. bands: a band with a page and a switch of its own (ns.BAND_SWITCH) as one row, its
	-- pages' (opened from it): Camera's Auto Cams.
	local function ListPages(hubName, bands)
		local pages, label = ns.HubCardPages(hubName)
		if not (pages and bands) then return pages, label end
		local list, had = {}, {}
		for _, page in ipairs(pages) do
			local id = page.section and hubName .. "/" .. page.section
			local state = id and (had[id] or ns.BandSwitchState(id))
			if not state then
				list[#list + 1] = page
			elseif not had[id] then
				had[id] = state
				list[#list + 1] = state
			end
		end
		return list, label
	end
	function ns.HubCards(parent, hubName, own, width, opts)
		opts = opts or {}
		local pages, hubLabel = ListPages(hubName, opts.bands)
		if not pages then return end
		local only, onlySub = opts.only, opts.sub
		local groups, byKey, loose = {}, {}, nil
		local bandPages = ns.bandPages or {}
		local cardOf = {}
		for _, page in ipairs(pages) do cardOf[page.name] = true end
		local function Link(id)
			if bandPages[id] and id ~= opts.here then return id end
		end
		for _, page in ipairs(pages) do
			local band, sub = page.section, page.sub
			if page.name ~= own and not page.dev and (not only or band == only) and (not onlySub or sub == onlySub) then
				local key = band and (band .. "/" .. (sub or "")) or false
				local entries = byKey[key]
				if not entries then
					entries = {}
					byKey[key] = entries
					if not band then
						loose = { "", entries }
					else
						local bandId = hubName .. "/" .. band
						-- (A group in a band: its band's heading over it first, once,
						-- holding all its groups' pages for its right-click. Not on
						-- the band's own page: its title is
						-- that; qe792's shots had "Visions" under "Visions".)
						if sub and not only and not byKey[band] then
							byKey[band] = { ns.BandLabel(band), {}, band = Link(bandId), cards = false }
							groups[#groups + 1] = byKey[band]
						end
						-- (opts.title on a band's page: for the heading that names
						-- the page, "Combat" under "Combat" on Style > Interface >
						-- Combat in qe792.)
						local mine = only and opts.title
						local group = sub and { onlySub and mine or L[sub], entries, band = Link(bandId .. "/" .. sub), sub = true }
							or { mine or ns.BandLabel(band), entries, band = Link(bandId) }
						groups[#groups + 1] = group
					end
				end
				-- (opts.first: the hub's own General page among them, by the hub's
				-- name: Visions, not General, on the Cinematic page's Visions tab.)
				local label = page.label
				if opts.first and label == L["General"] then label = hubLabel or label end
				label = opts.labels and opts.labels[page.name] and L[opts.labels[page.name]] or label
				local entry = { label = label, texture = page.icon, open = page.name, note = NoteOf(hubName, page),
					tabs = TabsOf(hubName, page.name, cardOf) }
				-- (Off too: "a and false or nil" gave nil, no dot, 2026-11-16.)
				if page.hasSwitch then entry.state = page.on and not page.held end
				entries[#entries + 1] = entry
				local head = sub and byKey[band]
				if head then head[2][#head[2] + 1] = entry end
			end
		end
		-- (Pages in no band first, no heading: the hub's own General on the
		-- Cinematic page's tabs, Addons' every page under "Addons > General".)
		-- (opts.bandFirst: that band's groups next, before the others: the
		-- Cinematic page's Camera tab, Special Cams over Auto Cams.)
		if opts.bandFirst then
			local front, rest = {}, {}
			for _, group in ipairs(groups) do
				local into = (byKey[opts.bandFirst .. "/"] == group[2] or byKey[opts.bandFirst] == group) and front or rest
				into[#into + 1] = group
			end
			for _, group in ipairs(rest) do front[#front + 1] = group end
			groups = front
		end
		if loose then table.insert(groups, 1, loose) end
		-- (opts.flat: every page in one group, no headings, in the hub's order: Atmosphere's and Visions' lists.)
		if opts.flat and #groups > 0 then
			local all = {}
			for _, group in ipairs(groups) do
				for _, entry in ipairs(group.cards ~= false and group[2] or {}) do all[#all + 1] = entry end
			end
			-- (A page in no band sits where the hub has it, not first: Camera's Quick Cams after Auto Cams.)
			local rank = {}
			for i, page in ipairs(pages) do rank[page.name] = i end
			table.sort(all, function(a, b) return rank[a.open] < rank[b.open] end)
			groups = { { "", all } }
		end
		-- (opts.extra: { ["band/sub"] = { entry, ... } }, cards for pages that are
		-- no icon of the hub, at the end of that group: Style > Pages' Cast Bars
		-- and Names, each with a Theme tick, 2026-12-06.)
		-- (Not one whose page is a card of the hub already: Names, a Style page
		-- again since d6797251, showed twice, the extra with no dot. Checkup
		-- 2026-12-10, stylenamesdotmatrix.)
		for key, more in pairs(opts.extra or {}) do
			local entries = byKey[key]
			for _, entry in ipairs(entries and more or {}) do
				if not cardOf[entry.open] and (ns.settingsCanvases[entry.open] or ns.IsHubPage(entry.open)) then
					entries[#entries + 1] = entry
				end
			end
		end
		if #groups == 0 then return end
		if opts.title and not only then groups[1][1] = opts.title end
		local dots = {}
		local holder
		-- (A heading's right-click: this list painted again, the page's
		-- controls by ns.RefreshOptions. columns, leadWidth, rightRoom, tip:
		-- ns.MakeCardList's.)
		holder = ns.MakeCardList(parent, groups, width, { dots = dots, control = opts.control,
			onFlip = function() holder.Refresh() end, columns = opts.columns, compact = opts.compact, roomy = opts.roomy, secondColumn = opts.secondColumn, indent = opts.indent, leadWidth = opts.leadWidth,
			rightRoom = opts.rightRoom, tip = opts.tip })
		-- (Kept for the checks: Tools/offline/hubcards.lua, /cine debug favstars.)
		holder.dots, holder.hub = dots, hubName
		ns.hubCardsMade = ns.hubCardsMade or {}
		local key = opts.key or (only and (hubName .. ":" .. only .. (onlySub and ("/" .. onlySub) or ""))) or hubName
		ns.hubCardsMade[key] = holder
		holder.key = key
		-- (One walk of the hub's pages a paint: its dots, or the controls by page.)
		local states = opts.control and {} or nil
		function holder.Refresh()
			for _, page in ipairs(ListPages(hubName, opts.bands) or {}) do
				local dot = dots[page.name]
				if dot and page.hasSwitch then
					if dot.SetHeld then dot:SetHeld(page) end -- (a compact row's pill: dimmed when held)
					dot:SetTexture(ns.HUB_DOTS[page.on and not page.held])
				end
				if states then states[page.name] = page end
			end
			if states then
				for _, card in ipairs(holder.cards) do
					if card.control and card.control.Paint then card.control.Paint(states[card.entry.open]) end
				end
			end
			holder.PaintHeads()
		end
		return holder
	end
end

-- A band's own switch on its page (2026-12-18, the user: Auto Cams had none): by the band's id, the key
-- of the switch by its title (Auto Cams' page: ns.MakeAutoCamsPage). It holds the pages of the band (their
-- keys' master, Core.lua's PAGE_SWITCH).
ns.BAND_SWITCH = { ["Camera/Cameras"] = { key = "cameraAuto", label = "Auto Cams", hub = "Camera", band = "Cameras",
	icon = "Interface\\Icons\\Spell_Holy_MindVision", tip = "Turns every camera that plays by itself on or off." } }
-- A band switch as the Overview reads it (a page's state, as ns.HubPageStates gives one): its row's name is
-- the band's id. Held while the switch over it (Enable Cameras) is off.
function ns.BandSwitchState(id)
	local def = ns.BAND_SWITCH[id]
	local db = ns.GetDB()
	if not def or not db then return nil end
	local held = ns.MasterOff(def.key, db) and true or false
	return { name = id, label = L[def.label], icon = def.icon, hasSwitch = true, section = def.band, key = def.key,
		on = not held and db[def.key] ~= false, held = held, fixed = held }
end
function ns.FlipBandSwitch(id)
	local def = ns.BAND_SWITCH[id]
	local db = ns.GetDB()
	if not def or not db or ns.MasterOff(def.key, db) then return end
	db[def.key] = db[def.key] == false
	if PlaySound and SOUNDKIT then
		PlaySound(db[def.key] and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
	end
	Refresh()
	if ns.PaintPageSwitches then ns.PaintPageSwitches() end
end
-- Camera > Auto Cams' page (2026-12-18, the user: "it should be these plus those"): the
-- cameras that play by themselves and yours, each with what starts it, where and how it
-- moves (AutoCamsPage.lua, 2026-12-25). Its place in the hub:
-- ns.AddBandPages; nil with Cameras left out. Made at
-- login: its frames (the title); the cameras and cards the first time it's needed.
-- (On ns: this file's main chunk is near Lua's 200 locals.)
function ns.MakeAutoCamsPage()
	if not (ns.CreateAutoCamsPage and ns.ModuleLoaded("cameras")) then return end
	local canvas, content = CreateScrollPage()
	local title = Label(content, "GameFontNormalLarge", ns.BandLabel("Cameras"))
	title:SetPoint("TOPLEFT", 16, -16)
	canvas.bandShown = "Camera/Cameras" -- (what ns.ShownOptionsPage and the checks read, as the shared page's)
	-- (Its name and switch sit in the path at the top, as the other card pages'.)
	local spot = CreateFrame("Frame", nil, content)
	spot:SetSize(1, 18)
	spot:SetPoint("LEFT", title, "RIGHT", 1, 0)
	content.pageHelp, content.pageTitle = spot, title
	-- (Reset page is in the menu at the top right.)
	canvas.resetButton:HookScript("OnShow", canvas.resetButton.Hide)
	canvas.resetButton:Hide()
	-- (Its own switch, cameraAuto, over every camera here: the user, 2026-12-18, "no toggle for auto cams".
	-- ns.BAND_SWITCH: the Overview's row.)
	local def = ns.BAND_SWITCH["Camera/Cameras"]
	PageSwitch(content, def.key, L["Enable Page"], L[def.tip], title)
	canvas.autoSwitch = content.pageSwitch -- (the checks': Tools/offline/hubcards.lua)
	lazyPages.Add(canvas, "Auto Cams", function()
		ns.CreateAutoCamsPage(ns.lowHealthKit, canvas, content, def.key)
	end)
	canvas:SetScript("OnShow", PageShown(Refresh, content))
	return canvas, content
end

-- (The Addons hub's General page, its pages as cards: gone 2026-12-09 with
-- the hub; the Interface hub's Addons band page (ns.AddBandPages) shows them.)

-- Sub-page: the Visions hub's General (2026-11-16): every Vision as a card
-- (ns.HubCards). (On ns: this file's main chunk is near Lua's 200 locals.)
function ns.CreateVisionsGeneralPanel()
	local canvas, content = CreateScrollPage()
	local title = Label(content, "GameFontNormalLarge", L["Visions"])
	title:SetPoint("TOPLEFT", 16, -16)
	-- (Visions left out, Modules.lua: only the Load Visions box, no switch or cards.)
	local loadedNow = ns.ModuleLoaded("visions")
	-- (General and Style, the look every Vision shares: only with Style left out, since
	-- 2026-12-11 (a tab of Style General's otherwise, the user's pick).)
	if loadedNow and not ns.ModuleLoaded("style") then ns.VisionsGeneralTabs(content, title, 1) end
	local intro = PageIntro(content, title, loadedNow and L["Every Vision at a glance; click a card to open it."]
		or L["Visions aren't loaded: none of them run, and their pages are gone."])
	-- (Its switch: a master over every Vision page's, as Enable Style is over its
	-- pages (Core.lua PAGE_SWITCH). It was a cascade (2026-11-16) that switched
	-- each page off and back: the user, 2026-11-25, "Make Visions a master". Off,
	-- no Vision runs; the pages' own switches stay as they are. Audit 2026-11-25.)
	if loadedNow then
		content.areaChoice = "Visions General" -- (before its switch is made: MakeHeaderSwitch)
		PageSwitch(content, "visionsAll", L["Enable Page"], L["Turns all Visions on or off."], intro, function()
			-- (What the Visions put on frames and plates, put right now; their loops
			-- ask again within a second.)
			if ns.RefreshOutsideCine then ns.RefreshOutsideCine(true) end
			if ns.PaintPageSwitches then ns.PaintPageSwitches() end
			if content.RefillCards then content.RefillCards() end -- (its cards' dots as they are now)
		end)
	end
	-- Load Visions (2026-11-21, Modules.lua): its top line's Load button
	-- (ns.LoadPartButton); left out, from the next reload no Vision's code
	-- runs at all (Visions/, and Vitals, Death and Teleport in Atmosphere/).
	ns.LoadPartButton(content, "visions")

	-- (The cards below are made the first time the page is needed, not at
	-- login: lazyPages, 2026-12-03, Tools/lazy-pages-plan.md. Not indented a
	-- step more, to keep the change small.)
	local function MakeBody()
	local cards
	-- (Made once, its dots painted again after: it was made again on every
	-- show and every switch flip till 2026-12-06, its old frames left behind.)
	local function Fill()
		if not loadedNow then return end
		if cards then
			cards.Refresh()
			return
		end
		cards = ns.AreaList(ns.lowHealthKit, content, "Visions", "Visions General")
		if not cards then return end
		cards:SetPoint("TOPLEFT", intro, "BOTTOMLEFT", -4, -14)
		FitContentHeight(content)
	end
	content.RefillCards = Fill
	Fill() -- (made with the page's body, as every hub's General's)
	canvas:SetScript("OnShow", PageShown(function()
		Refresh()
		Fill()
	end, content))
	end
	lazyPages.Add(canvas, "Visions General", MakeBody)
	canvas:Hide()
	RegisterSubpage(canvas, "Visions General", L["General"])
end

-- Sub-page: the Cooldown Manager (the game's, or Forever Enhanced Cooldown Manager).
-- (With Style loaded: one page for all its tabs, Style/CooldownPage.lua. Below: with it left out, Modules.lua.)
function PageMakers.CreateCooldownPanel()
	if ns.CreateCooldownPage then return ns.CreateCooldownPage(ns.lowHealthKit) end
	local canvas, content = CreateScrollPage()

	local title = Label(content, "GameFontNormalLarge", L["Cooldown Manager"])
	-- (The Cooldown Manager icon's Settings tab, its Show in first, 2026-11-17:
	-- its tabs over the title. The Timers icon's tab before.)
	local timerTabs, ShowOuter = ns.PageTabs(content, ns.ShowInTabs("cdm"), ns.ShowInIndex("cdm", "Cooldown Manager"))
	title:SetPoint("TOPLEFT", timerTabs, "BOTTOMLEFT", 8, -14)

	local subtitle = PageIntro(content, title,
		L["CineMode hides the Cooldown Manager: pick when it shows."])

	-- The page's master switch: off, everything below greys out and does
	-- nothing; the Cooldown Manager still fades as its Standard Frames row says.
	local handleCheck = PageSwitch(content, "handleCooldowns", L["Enable Page"],
		L["Turns this page's Cooldown Manager settings on or off."], subtitle)
	local function Handled() return ns.PageSetting("handleCooldowns") end

	-- The page's two parts (ns.PageTabsBelow, its tabs not drawn: the icon's
	-- pick them, on the line over the title since 2026-11-19): the spell icons
	-- and their situations (CDM) and the Cooldown Manager's other settings.
	-- (Its Addon Frame Links: the Addons hub's Links page since 2026-11-17.)
	local tabHosts, PickPart, TabsShown = ns.PageTabsBelow(content, handleCheck, {
		{ L["CDM"], L["Each bar's and spell's icons: when they show, numbers, keybinds and more."] },
		{ L["Settings"], L["Smart set, and how icons flash when a cooldown ends."] },
	}, "Cooldown Manager/page", nil, nil, nil, nil, true)
	ns.ShowInParts(canvas, content, title, "cdm", PickPart, ShowOuter, { label = "Cooldown Manager",
		icon = "Interface\\Icons\\Spell_Nature_TimeStop", titles = { L["Cooldown Manager"], L["Cooldown Settings"] },
		switchLabel = "Cooldown Manager" })
	ns.LinkPointer(content, { "cooldowns" })

	-- (Everything below is made the first time the page is needed, not at
	-- login: lazyPages, 2026-12-03, Tools/lazy-pages-plan.md. Not indented a
	-- step more, to keep the change small.)
	local function MakeBody()
	local icons, settings = tabHosts[1], tabHosts[2]

	-- (Its other settings: the Flash style, below. Stay up while recharging,
	-- keybinds, numbers, Use the spell's cooldown and stacks went into the
	-- bars' and spells' rows on the CDM tab, 2026-11-19: their + buttons.)

	-- Each spell's icon: always shown (the game's own), only when ready in
	-- fights, or only while recharging. A row per spell in the Cooldown
	-- Manager's spell bars now, grouped by bar as in its settings, then any
	-- set that aren't in it.
	local readyHeader = Label(icons, "GameFontNormal", L["Spell icons"])
	readyHeader:SetPoint("TOPLEFT", icons, "TOPLEFT", 2, 0)
	-- (Its note under it gone, and Smart set and Reset onto the Settings tab, 2026-11-19.)
	-- Beside it, the game's own Cooldown Manager settings (which spells are in
	-- which bar), opened from here (2026-11-19). Hidden on a client without it.
	local gameCDM = ns.PanelButton(icons)
	gameCDM:SetText(L["Open CDM"])
	-- (As wide as its name and icon, at the right edge of the spells' panel,
	-- level with the heading. Made to stand out, 2026-11-19: the Cooldown
	-- Manager's own icon before its name, a gold edge all round, brighter
	-- under the pointer; plain, it read as a label.)
	-- (As wide as the longer of its two names, Open CDM and Close CDM, so it
	-- doesn't jump as it changes.)
	local gameText = gameCDM.GetFontString and gameCDM:GetFontString()
	local function TextWidth()
		local width = gameText and gameText:GetStringWidth()
		return type(width) == "number" and width or 0
	end
	local gameWidth = TextWidth()
	gameCDM:SetText(L["Close CDM"])
	gameWidth = math.max(gameWidth, TextWidth())
	gameCDM:SetText(L["Open CDM"])
	gameCDM:SetSize(math.max(gameWidth + 52, 100), 26)
	gameCDM:SetPoint("RIGHT", icons, "TOPLEFT", 618, -6)
	do
		local mark = gameCDM:CreateTexture(nil, "OVERLAY")
		mark:SetSize(18, 18)
		mark:SetPoint("LEFT", gameCDM, "LEFT", 6, 0)
		mark:SetTexture("Interface\\Icons\\Spell_Nature_TimeStop")
		mark:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		if gameText then
			gameText:ClearAllPoints()
			gameText:SetPoint("LEFT", mark, "RIGHT", 6, 0)
		end
		local edges = {}
		for _, side in ipairs({ { "TOPLEFT", "TOPRIGHT", nil, 1 }, { "BOTTOMLEFT", "BOTTOMRIGHT", nil, 1 },
			{ "TOPLEFT", "BOTTOMLEFT", 1, nil }, { "TOPRIGHT", "BOTTOMRIGHT", 1, nil } }) do
			local edge = gameCDM:CreateTexture(nil, "OVERLAY")
			edge:SetPoint(side[1])
			edge:SetPoint(side[2])
			if side[3] then edge:SetWidth(side[3]) else edge:SetHeight(side[4]) end
			edge:SetColorTexture(1, 0.82, 0, 0.7)
			edges[#edges + 1] = edge
		end
		local function Edge(alpha)
			for _, edge in ipairs(edges) do edge:SetColorTexture(1, 0.82, 0, alpha) end
		end
		gameCDM:HookScript("OnEnter", function() Edge(1) end)
		gameCDM:HookScript("OnLeave", function() Edge(0.7) end)
	end
	gameCDM.searchSkip = true
	Tooltip(gameCDM, L["Opens the game's own Cooldown Manager settings."])
	local function GameCDMFrame()
		if not _G.CooldownViewerSettings and C_AddOns and C_AddOns.LoadAddOn then
			pcall(C_AddOns.LoadAddOn, "Blizzard_CooldownViewer")
		end
		local frame = _G.CooldownViewerSettings
		return type(frame) == "table" and type(frame.Show) == "function" and frame or nil
	end
	-- (Opened docked on the right of the options window, its top level with
	-- the window's, almost a panel of it: clicked again, or the page closed,
	-- it closes. Our window: the frame under UIParent that the page is in.)
	-- Docked only while we opened it, and only until it's dragged: its own
	-- points kept as we dock it and put back as it closes, so opened from
	-- anywhere else it's where the game has it. Dragged, it stays where it's
	-- put (it's the player's spot then, nothing put back).
	local gameCDMOpened = false
	local dock = { saved = nil, hooked = false } -- saved: its points before docking
	local function Undock(frame)
		local saved = dock.saved
		dock.saved = nil
		if not saved then return end
		pcall(frame.ClearAllPoints, frame)
		for _, point in ipairs(saved) do pcall(frame.SetPoint, frame, unpack(point)) end
		-- (It had none: somewhere on screen all the same, not left on nothing.)
		if #saved == 0 then pcall(frame.SetPoint, frame, "CENTER", UIParent, "CENTER", 0, 0) end
	end
	local function HookDock(frame)
		if dock.hooked then return end
		dock.hooked = true
		frame:HookScript("OnHide", function(self)
			gameCDMOpened = false
			Undock(self)
		end)
		-- (Dragged: its own spot from then on.)
		if type(frame.StartMoving) == "function" then
			hooksecurefunc(frame, "StartMoving", function() dock.saved = nil end)
		end
	end
	local function OptionsWindow() return ns.OptionsWindowOf(canvas) end
	gameCDM:SetScript("OnClick", function()
		local frame = GameCDMFrame()
		if not frame then return end
		if frame:IsShown() then
			pcall(frame.Hide, frame)
			gameCDMOpened = false
			return
		end
		HookDock(frame)
		pcall(frame.Show, frame)
		local window = OptionsWindow()
		if window and window ~= frame then
			local saved = {}
			for i = 1, ns.NumPoints(frame) do
				local ok, point, relativeTo, relativePoint, x, y = pcall(frame.GetPoint, frame, i)
				if ok and point then saved[#saved + 1] = { point, relativeTo, relativePoint, x, y } end
			end
			dock.saved = saved
			pcall(frame.ClearAllPoints, frame)
			pcall(frame.SetPoint, frame, "TOPLEFT", window, "TOPRIGHT", 6, -30)
		end
		gameCDMOpened = true
	end)
	canvas:HookScript("OnHide", function()
		local frame = gameCDMOpened and _G.CooldownViewerSettings
		gameCDMOpened = false
		if frame and frame:IsShown() then pcall(frame.Hide, frame) end
	end)
	-- Its name as the game's window is: Close CDM while it's open, however it
	-- was opened (here, the game's own button, a key), Open CDM once it's shut
	-- (2026-11-20, the user's ask: the Running button rule).
	local labelHooked = false
	local function GameCDMLabel()
		local frame = GameCDMFrame()
		local open = frame and frame:IsShown() and true or false
		gameCDM:SetText(open and L["Close CDM"] or L["Open CDM"])
		gameCDM.liveTip = open and L["Closes the game's own Cooldown Manager settings."]
			or L["Opens the game's own Cooldown Manager settings."]
		gameCDM.cdmOpen = open -- (for tests)
		if frame and not labelHooked then
			labelHooked = true
			frame:HookScript("OnShow", GameCDMLabel)
			frame:HookScript("OnHide", GameCDMLabel)
		end
	end
	gameCDM:HookScript("OnClick", GameCDMLabel)
	gameCDM:SetScript("OnShow", function(self)
		if not GameCDMFrame() then
			self:Hide()
			return
		end
		GameCDMLabel()
	end)
	RecordKey(icons, "cooldownReadyOnly") -- (for the page's Reset)
	RecordKey(icons, "cooldownReadyEarly")
	RecordKey(icons, "cooldownEarlyOn")
	RecordKey(icons, "cooldownRechargeOnly")
	RecordKey(icons, "cooldownNeedsPower")
	RecordKey(icons, "cooldownReadyAnyTime")
	RecordKey(icons, "cooldownGroupDefaults")
	RecordKey(icons, "cooldownProcOnly")
	RecordKey(icons, "cooldownMissingOnly")
	RecordKey(icons, "cooldownAlwaysShow")
	RecordKey(icons, "cooldownNeverShow")
	RecordKey(icons, "cooldownBuffMode")
	RecordKey(icons, "cooldownBuffGroups")
	RecordKey(icons, "cooldownSmartDefaults")
	RecordKey(icons, "cooldownFlashReady")
	RecordKey(icons, "cooldownPlaceGroups") -- (the grid's place groups and cells: CooldownRules.lua)
	RecordKey(icons, "cooldownSpellCells")
	RecordKey(icons, "cooldownBuffCells")
	RecordKey(icons, "cooldownGroupCells")
	RecordKey(icons, "cooldownRowSettings") -- (the rows' looks: the grid's Look)
	for _, key in ipairs({ "cooldownKeybinds", "cooldownFollowNumbers", "cooldownShowNumbers", "cooldownSpellNotBuff" }) do
		RecordKey(icons, key) -- (what a bar's row has until set)
	end
	-- (And what the bars' rows set: Stay up while recharging, Stacks and time left.)
	for _, key in ipairs({ "cooldownWhileRecharging", "cooldownAfterCombat", "cooldownUtilityWhileRecharging",
		"cooldownUtilityAfterCombat", "cooldownStacks" }) do
		RecordKey(icons, key)
	end
	-- The spell icons, as a grid (UI/CooldownGrid.lua, 2026-11-22, in place of
	-- each row's numbered lines and own settings): one bar per tab, its bar's
	-- row then its spells down, the place groups across, then Otherwise.
	local GROUP_WIDTH = 610
	-- Each group a tab of its own, in Heal Vision's folder look (ns.FolderTabs,
	-- made below), only those with spells now: the picked one's grid on the
	-- panel under them. The tab last picked is kept across reloads
	-- (SectionState, its id "Cooldown Manager/tab", open the group).
	local GROUP_ORDER = { "essential", "utility", "buffs", "bars", "other", "otherbuffs" }
	local picked = { id = "Cooldown Manager/tab", open = "essential" }
	-- (The panel's top left, under the tabs: placed once they're made.)
	local panelTop = CreateFrame("Frame", nil, icons)
	panelTop:SetSize(1, 1)
	local panel, groupTabs, ShowTab
	local noSpells = Label(icons, "GameFontDisable", L["Nothing in the Cooldown Manager right now."])
	-- Each bar's name, as the Cooldown Manager's settings group them.
	local GROUP_NAMES = {
		essential = L["Essential Cooldowns"], utility = L["Utility Cooldowns"],
		buffs = L["Tracked Buffs"], bars = L["Tracked Bars"],
		other = L["Not in the Cooldown Manager now"], otherbuffs = L["Buffs not in the Cooldown Manager now"],
	}
	-- (Their tabs' names: the full name is the bar's row in the grid.)
	local TAB_NAMES = {
		-- ("Essentials", as its row says: the user, 2026-11-22.)
		essential = L["Essentials"], utility = L["Utility"], buffs = L["Buffs"], bars = L["Bars"],
		other = L["Other"], otherbuffs = L["Other buffs"],
	}
	-- The groups of tracked buffs and bars, with modes of their own (ns.CooldownBuffMode).
	local BUFF_GROUP = { buffs = true, bars = true, otherbuffs = true }
	local groupSpells = {} -- group -> its spells (as last listed)
	local ListSpells -- (below)

	-- (The panel down past the grid: 12 above, 12 under.)
	local grid
	local function FitPanel()
		if panel and grid then panel:SetHeight(grid:GetHeight() + 24) end
	end
	grid = ns.CooldownGrid(icons, {
		width = GROUP_WIDTH - 16,
		Tooltip = Tooltip,
		Enabled = function() return Handled() and true or false end,
		Changed = function()
			FitPanel()
			-- (Each shown bar tab's warning again: a click can make or clear one.)
			if grid.TabWarning and groupTabs then
				for i, group in ipairs(GROUP_ORDER) do
					if groupTabs[i]:IsShown() then grid.TabWarning(groupTabs[i], group) end
				end
			end
			Refresh()
			FitContentHeight(content)
		end,
		KeyGet = KeyGet,
		KeyPut = KeyPut,
		-- (The tab's own name: "Essential bar" read badly and "bar" meant
		-- nothing, the user 2026-11-22: "just call it Essentials".)
		BarName = function(group)
			return TAB_NAMES[group] or tostring(group)
		end,
	})
	grid.Refresh = function()
		grid.Layout()
		FitPanel()
		-- (The tabs' warnings again too: settings can change with the page open,
		-- a profile, a test putting back; a "!" was left over, 2026-11-22.)
		if grid.TabWarning and groupTabs then
			for i, group in ipairs(GROUP_ORDER) do
				if groupTabs[i]:IsShown() then grid.TabWarning(groupTabs[i], group) end
			end
		end
	end
	controls[#controls + 1] = grid

	-- A bar's tab warns (an amber "!", its tooltip saying what) when a cell on
	-- it can never take effect: set in a scene that never applies or has no
	-- places (ns.CooldownDeadCells; the user, 2026-11-22).
	local GetSpellName = (C_Spell and C_Spell.GetSpellName) or function(id) return (GetSpellInfo(id)) end
	local function TabWarning(tab, group)
		if not tab.warnMark then
			tab.warnMark = tab:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
			tab.warnMark:SetText("!")
			tab.warnMark:SetTextColor(0.88, 0.65, 0.29)
			tab.warnMark:SetPoint("RIGHT", tab, "RIGHT", -5, 1)
			tab:HookScript("OnEnter", function(self)
				local lines = self.warnLines
				if not lines then return end
				if not GameTooltip:IsOwned(self) then
					GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
					GameTooltip:SetText(self:GetText() or "", 1, 0.82, 0)
				end
				GameTooltip:AddLine(L["Set here but never takes effect:"], 0.88, 0.65, 0.29, true)
				for _, line in ipairs(lines) do GameTooltip:AddLine(line, 0.9, 0.88, 0.84, true) end
				GameTooltip:Show()
			end)
			tab:HookScript("OnLeave", function() GameTooltip:Hide() end)
		end
		local kind = BUFF_GROUP[group] and "buff" or "spell"
		local dead = ns.CooldownDeadCells(group, kind, groupSpells[group])
		local lines
		for i, each in ipairs(dead) do
			if i > 6 then
				lines[#lines + 1] = L["and %d more"]:format(#dead - 6)
				break
			end
			local name
			if each[1] == group then name = GROUP_NAMES[group] or tostring(group)
			else
				local ok, spellName = pcall(GetSpellName, each[1])
				name = ok and type(spellName) == "string" and spellName or tostring(each[1])
			end
			lines = lines or {}
			lines[#lines + 1] = (each[3] == "todo" and L["%s in %s (no locations yet)"] or L["%s in %s (never applies)"]):format(
				name, each[2])
		end
		tab.warnLines = lines
		tab.warnMark:SetShown(lines ~= nil)
		-- (The width and the name's place are the tabs' layout's, ns.FolderTabs: a picked tab with a
		-- switch keeps its room and its name at the left. Laid out again only when the warning changes.)
		local extra, shift = lines and 10 or 0, lines and -4 or 0
		if tab.warnExtra ~= extra then
			tab.warnExtra, tab.warnShift = extra, shift
			if groupTabs.relayout then groupTabs.relayout() end
			if not tab.labelLeft then
				tab.label:ClearAllPoints()
				tab.label:SetPoint("CENTER", shift, 1)
			end
		end
	end
	grid.TabWarning = TabWarning

	-- Every group's spells, then those set on their own that aren't in the
	-- Cooldown Manager now (spells, then buffs).
	function ListSpells()
		if ns.CooldownKeysToBase then ns.CooldownKeysToBase() end
		local db, store = ns.GetDB(), ns.GetDB()
		local list = ns.CooldownManagerSpells()
		local listed = { spell = {}, buff = {} }
		for _, spell in ipairs(list) do
			listed[BUFF_GROUP[spell.group] and "buff" or "spell"][spell.id] = true
		end
		for _, set in ipairs({
			{ "other", "spell", { db.cooldownReadyOnly, db.cooldownRechargeOnly, db.cooldownProcOnly, db.cooldownMissingOnly,
				db.cooldownNeverShow,
				store.cooldownAlwaysShow, db.cooldownSpellCells,
				-- (Its When ready parts, Flash or looks alone kept it unlisted, so they
				-- couldn't be undone. Audit, 2026-11-22.)
				db.cooldownNeedsPower, db.cooldownEarlyOn, db.cooldownReadyEarly, db.cooldownReadyAnyTime,
				db.cooldownFlashReady }, { db.cooldownRowSettings } },
			{ "otherbuffs", "buff", { db.cooldownBuffMode, db.cooldownBuffCells } },
		}) do
			local group, seen, missing = set[1], listed[set[2]], {}
			-- (The rows' looks are one table for spells and buffs: a tracked buff's
			-- Ring landed it in Other as a spell too, 2026-11-23. Listed either
			-- way, it isn't missing.)
			local both = {}
			for _, own in ipairs(set[4] or {}) do both[own] = true end
			local tables = {}
			for _, own in ipairs(set[3]) do tables[#tables + 1] = own end
			for _, own in ipairs(set[4] or {}) do tables[#tables + 1] = own end
			-- (Only this character's: the settings are every character's, so a
			-- shaman's Water Shield had a row on a warlock, 2026-12-03.)
			local Yours = ns.CooldownSpellIsYours or function() return true end
			for _, own in ipairs(tables) do
				for id in pairs(type(own) == "table" and own or {}) do
					if type(id) == "number" and not seen[id] and not (both[own] and (listed.spell[id] or listed.buff[id]))
						and Yours(id) then
						seen[id] = true
						missing[#missing + 1] = id
					end
				end
			end
			table.sort(missing)
			for _, id in ipairs(missing) do list[#list + 1] = { id = id, group = group } end
		end
		wipe(groupSpells)
		for _, spell in ipairs(list) do
			groupSpells[spell.group] = groupSpells[spell.group] or {}
			table.insert(groupSpells[spell.group], spell.id)
		end
		-- The tabs of the groups with spells; the picked one's, or the first.
		SectionState.Restore(picked)
		local shown
		for i, group in ipairs(GROUP_ORDER) do
			local has = groupSpells[group] ~= nil
			groupTabs[i]:SetShown(has)
			if has then TabWarning(groupTabs[i], group) end
			if has and (not shown or group == picked.open) then shown = i end
		end
		local group = shown and GROUP_ORDER[shown]
		if group then
			ShowTab(shown)
			grid:ClearAllPoints()
			grid:SetPoint("TOPLEFT", panelTop, "TOPLEFT", 10, -12)
			grid.ShowBar(group, groupSpells[group])
			FitPanel()
		end
		grid:SetShown(group ~= nil)
		panel:SetShown(group ~= nil)
		noSpells:SetShown(group == nil)
	end
	-- The tabs (their full names their tips).
	local tabList = {}
	for i, group in ipairs(GROUP_ORDER) do tabList[i] = { TAB_NAMES[group], GROUP_NAMES[group] } end
	local base, height
	panel, groupTabs, ShowTab, base, height = ns.FolderTabs(icons, tabList, function(i)
		SectionState.Save(picked, GROUP_ORDER[i])
		ns.SetPageGate(icons, ns.CDM_TABS[GROUP_ORDER[i]]) -- (the list greyed with its bar's tab off)
		ListSpells()
		Refresh()
		FitContentHeight(content)
	end, nil, GROUP_WIDTH + 8)
	-- (Each bar's tab a container, 2026-11-17: its own switch; its spells are
	-- the one list's, greyed by ns.SetPageGate, left shown: ns.CooldownSpellMode.)
	for i, group in ipairs(GROUP_ORDER) do
		local holder = CreateFrame("Frame", nil, icons)
		holder:SetSize(1, 1)
		ns.TabContainer(groupTabs[i], holder, ns.CDM_TABS[group], "handleCooldowns")
	end
	-- (Under Smart set and the Flash style: placed below, once they're made.)
	panel:SetPoint("TOPLEFT", panelTop, "TOPLEFT")
	panel:SetWidth(620) -- (the grid inside it: UI/CooldownGrid.lua)
	base:SetPoint("TOPLEFT", panelTop, "TOPLEFT")

	-- Smart set (db.cooldownSmartDefaults): until you set a bar's mode, its
	-- spells with no cooldown that you haven't set yourself go by what they
	-- cost (ns.SmartCooldownMode): When ready with Resources for a resource you
	-- build up (Maelstrom), When it procs for the rest. Off: by their group's
	-- setting.
	-- (On the Settings tab, at its top, since 2026-11-19.)
	local smartSet = Check(settings, "cooldownSmartDefaults", L["Smart set"],
		L["Sets spells you haven't set yourself based on what they cost."],
		function(value)
			KeyPut("cooldownSmartDefaults", value)
			ListSpells()
			Refresh()
		end)
	smartSet:SetPoint("TOPLEFT", settings, "TOPLEFT", 0, 0)
	-- Reset: just the spell icons' settings (the page's Reset does the rest too).
	local SPELL_ICON_KEYS = { cooldownReadyOnly = true, cooldownReadyEarly = true, cooldownEarlyOn = true,
		cooldownRechargeOnly = true, cooldownNeedsPower = true, cooldownReadyAnyTime = true, cooldownGroupDefaults = true,
		cooldownProcOnly = true, cooldownMissingOnly = true, cooldownAlwaysShow = true, cooldownNeverShow = true, cooldownBuffMode = true, cooldownBuffGroups = true, cooldownSmartDefaults = true,
		cooldownFlashReady = true, cooldownPlaceGroups = true, cooldownSpellCells = true, cooldownBuffCells = true,
		cooldownGroupCells = true,
		cooldownRowSettings = true }
	local iconsReset = ns.PanelButton(settings)
	iconsReset:SetSize(60, 20)
	iconsReset:SetPoint("LEFT", smartSet.Text or smartSet.text or smartSet, "RIGHT", 16, 0)
	iconsReset:SetText(L["Reset"])
	iconsReset.searchSkip = true
	Tooltip(iconsReset, L["Resets every icon setting to the active profile's."])
	iconsReset:SetScript("OnClick", function()
		-- (content: the page its keys are recorded on, the icons tab's recordAs.
		-- Without it ResetPage found no keys and reset nothing, 2026-12-10.)
		ns.ShowPopup("CINEMATIC_RESET_PART", nil, nil, { content = content, keys = SPELL_ICON_KEYS,
			after = function()
				ListSpells()
				Refresh()
			end })
	end)

	-- The Flash style, for every spell with Flash ticked (Frames.lua): a
	-- glow, the icon growing with each beat, a colored border, and how long.
	-- (Its switch first: off, no spell flashes, the style greyed under it.)
	local flashLabel = Check(settings, "cooldownFlash", L["Flash"],
		L["Spells with Flash set flash as their cooldown ends. Off: none do."],
		function(value)
			KeyPut("cooldownFlash", value)
			Refresh()
		end)
	flashLabel:SetPoint("TOPLEFT", smartSet, "BOTTOMLEFT", 0, -14)
	local flashGlow = Check(settings, "cooldownFlashGlow", L["Glow"],
		L["The icon glows bright and dim while it flashes."])
	flashGlow:SetPoint("LEFT", flashLabel.Text or flashLabel.text or flashLabel, "RIGHT", 16, 0)
	local flashGrow = Check(settings, "cooldownFlashGrow", L["Grow"],
		L["The icon grows a little and shrinks back with each beat while it flashes."])
	flashGrow:SetPoint("LEFT", flashGlow.Text or flashGlow.text or flashGlow, "RIGHT", 12, 0)
	local flashBorder = Check(settings, "cooldownFlashBorder", L["Border"],
		L["A border in the color beside it around the icon while it flashes."])
	flashBorder:SetPoint("LEFT", flashGrow.Text or flashGrow.text or flashGrow, "RIGHT", 12, 0)
	local flashSwatch = CreateFrame("Button", nil, settings)
	flashSwatch:SetSize(20, 20)
	flashSwatch:SetPoint("LEFT", flashBorder.Text or flashBorder.text or flashBorder, "RIGHT", 6, 0)
	local swatchEdge = flashSwatch:CreateTexture(nil, "BACKGROUND")
	swatchEdge:SetAllPoints()
	swatchEdge:SetColorTexture(0.6, 0.6, 0.6, 1)
	local swatchColor = flashSwatch:CreateTexture(nil, "ARTWORK")
	swatchColor:SetPoint("TOPLEFT", 2, -2)
	swatchColor:SetPoint("BOTTOMRIGHT", -2, 2)
	Tooltip(flashSwatch, L["Click to choose the flash's border color."])
	RecordKey(content, "cooldownFlashR")
	RecordKey(content, "cooldownFlashG")
	RecordKey(content, "cooldownFlashB")
	flashSwatch.Refresh = function()
		local db = ns.GetDB()
		swatchColor:SetColorTexture(db.cooldownFlashR, db.cooldownFlashG, db.cooldownFlashB, 1)
	end
	flashSwatch:SetScript("OnClick", function()
		local db = ns.GetDB()
		OpenColorPicker(db.cooldownFlashR, db.cooldownFlashG, db.cooldownFlashB, function(r, g, b)
			db.cooldownFlashR, db.cooldownFlashG, db.cooldownFlashB = r, g, b
			flashSwatch.Refresh()
		end)
	end)
	controls[#controls + 1] = flashSwatch
	local flashTest = ns.PanelButton(settings)
	flashTest:SetSize(60, 20)
	flashTest:SetPoint("LEFT", flashSwatch, "RIGHT", 16, 0)
	flashTest:SetText(L["Test"])
	flashTest.searchSkip = true
	Tooltip(flashTest, L["Flashes every icon in the Essential and Utility bars once, in this style."])
	flashTest:SetScript("OnClick", function() ns.TestCooldownFlash() end)
	local flashTime = Slider(settings, "cooldownFlashTime", L["Flash for"], 1, 6, 0.5,
		function(value) return L["%.1f sec"]:format(value) end)
	flashTime:SetPoint("TOPLEFT", flashLabel, "BOTTOMLEFT", 2, -24)
	Tooltip(flashTime, L["How long the icon flashes once its cooldown ends."])
	GreyUnless(flashLabel, function(db) return db.handleCooldowns end)
	for _, control in ipairs({ flashGlow, flashGrow, flashBorder, flashTime }) do
		GreyUnless(control, function(db) return db.handleCooldowns and db.cooldownFlash ~= false end)
	end
	panelTop:SetPoint("TOPLEFT", readyHeader, "BOTTOMLEFT", 0, -12 - height)
	noSpells:SetPoint("TOPLEFT", readyHeader, "BOTTOMLEFT", 0, -16)

	-- The game's Cooldown Manager turned on while the page is open (the hub's
	-- off card, ns.GAME_OPTION_PAGES, had it hidden): its spells read again,
	-- and once more as its bars fill a moment later.
	local cvarWatch = CreateFrame("Frame")
	cvarWatch:RegisterEvent("CVAR_UPDATE")
	cvarWatch:SetScript("OnEvent", function(_, _, name)
		if canvas:IsShown() and type(name) == "string" and name:lower() == "cooldownviewerenabled" then
			ListSpells()
			Refresh()
			C_Timer.After(0.5, function()
				if canvas:IsShown() then
					ListSpells()
					Refresh()
					FitContentHeight(content)
				end
			end)
		end
	end)

	-- (For tests, Dev/CdmGridTest.lua: the CDM part, on a bar's tab, its grid shown.)
	ns.CdmShowSpells = function(group)
		PickPart(1)
		if group then SectionState.Save(picked, group) end
		ListSpells()
		Refresh()
		FitContentHeight(content)
	end
	-- (For tests: the grid, and the Open CDM button.)
	ns.CdmPageGrid = function() return grid, gameCDM, panel, groupTabs end

	local shown = PageShown(Refresh, content)
	canvas:SetScript("OnShow", function()
		ListSpells()
		shown()
		TabsShown()
	end)
	end
	lazyPages.Add(canvas, "Cooldown Manager", MakeBody)
	canvas:Hide()
	RegisterSubpage(canvas, L["Cooldown Manager"])
end

-- Sub-pages: the visions, each a way of showing just what matters, in a hub
-- of their own, each with its own switch (no General page). Duel Vision: the
-- plates of two players dueling near you (see Effects). Roll Vision: a window
-- of the group's loot rolls (RollWindow.lua). Heal Vision: the party and raid frames show only who
-- needs healing (HealVisionFrames.lua). Quest Vision: what you still need for
-- your quests (QuestMobs.lua, QuestGlow.lua).
function PageMakers.CreateVisionPanel()
	-- Roll Vision (Visions/RollPage.lua: none on a game without a loot history).
	if ns.CreateRollVisionPanel then ns.CreateRollVisionPanel(ns.lowHealthKit) end

	-- Duel Vision (Visions/DuelPage.lua).
	if ns.CreateDuelVisionPanel then ns.CreateDuelVisionPanel(ns.lowHealthKit) end

	-- Heal Vision (Visions/HealVisionPage.lua).
	if ns.CreateHealVisionPanel then ns.CreateHealVisionPanel(ns.lowHealthKit) end
end

-- Sub-page: tooltips. In CineMode, world tooltips and unit frames' hide by
-- kind out of combat, enemies, friendlies or everything else (the UI's too) in combat,
-- and all of them in the camera modes ticked.
function PageMakers.CreateExtrasPanel()
	local canvas, content = CreateScrollPage()
	extrasPanel = content

	local title = Label(content, "GameFontNormalLarge", L["Addon Frames"])
	title:SetPoint("TOPLEFT", 16, -16)

	-- One grid for every addon's frames: the supported addons' and the custom
	-- frames', under one set of headings and the Default row. (Their settings
	-- stay in sections of those names, for the profile modules' scopes: the
	-- custom frames' and the Default row's recorded as Custom frames.)
	SetSection(content, L["Supported addons"])
	local note = PageIntro(content, title, L["CineMode hides these addons' frames. Pick which ones show, and when."])
	local switch = PageSwitch(content, "handleAddonFrames", L["Enable Page"],
		L["Turns fading of other addons' frames in CineMode on or off."], note)
	local stack = Stack(switch, "check")

	-- In folder tabs: Loaded (the grid, for the addons loaded), Find frames
	-- (finding frames to add) and Not running (the addons installed but not
	-- loaded, then the rest supported). The grid's laid out afresh each time
	-- the page opens (most addons load after this one, so whether they're
	-- loaded isn't known when it's built). Each addon's rows (a suite's: suite
	-- = its name) sit under a header that opens and closes: its supported rows,
	-- then the frames you added (from no addon known: Other frames).
	local PANEL_W = THIRD_PARTY_LABEL_WIDTH + ns.GridWidth(THIRD_PARTY_LAYOUT) + 16
	local holder = CreateFrame("Frame", nil, content)
	holder:SetSize(PANEL_W, 1)
	stack:Add(holder, "label")
	local box = CreateFrame("Frame", nil, content)
	box:SetSize(PANEL_W - 16, 1)
	content.box = box
	local Layout, RefreshFound
	local tab = 1 -- (the part shown: 1 Loaded, 2 Find frames, 3 Not running, 4 Support files)
	local supportPanel -- (the Support files part's: FrameLinks.lua)
	local scanPanel -- (the Scan frames part's: UI/FrameScan.lua)
	local managerPanel, backBtn, managerTab -- (the Addons manager part's: UI/AddonsPage.lua, and its place in PARTS; the "< Addons" button on the other parts)
	-- (The Find frames part's parts, made further down.)
	local smart, foundHead, noneFound
	local foundRows, foundCount = {}, 0
	-- Each part an icon of its own in the Addons hub (2026-11-17, folder tabs
	-- till then), all on this one page: its tile's onSelect shows the part.
	-- (A frame with no height draws nothing: tabsPanel sized by Layout's Fit.)
	local tabsPanel, tabsHeight = CreateFrame("Frame", nil, content), 0
	local MakeExtras -- (the page's body, made the first time it's needed: below)
	local function ShowPart(i)
		if not MakeExtras("a part picked") then return end -- (its build stopped partway)
		-- (Find frames is a view of the Addons page now, UI/AddonsPage.lua: its name, a search, /cine find come here)
		if i == 2 and managerPanel and ns.AddonsPage.EnterFind then
			ns.AddonsPage.EnterFind()
			i = managerTab
		end
		tab = i
		if i == 2 then
			ns.FindFoundFrames()
			RefreshFound()
		else
			Layout()
			FitContentHeight(content)
		end
	end
	local PARTS = {
		{ name = "Advanced Frames", icon = "Interface\\Icons\\INV_Misc_Gear_01", label = "Loaded" },
		{ name = "Addon Find Frames", icon = "Interface\\Icons\\INV_Misc_Spyglass_01", label = "Find frames" },
		{ name = "Addon Not Running", icon = "Interface\\Icons\\Spell_Nature_Sleep", label = "Not running" },
		{ name = "Addon Support Files", icon = "Interface\\Icons\\INV_Scroll_04", label = "Support files" },
		{ name = "Addon Scan Frames", icon = "Interface\\Icons\\INV_Misc_Spyglass_02", label = "Scan frames" },
	}
	-- (managerTab, declared above ShowPart: the one-page Addons manager's part, UI/AddonsPage.lua)
	if ns.BuildAddonsPanel then
		PARTS[#PARTS + 1] = { name = "Advanced Frames", icon = "Interface\\Icons\\INV_Misc_Gear_01", label = "Addons" }
		managerTab = #PARTS
		tab = managerTab
	end
	-- (The manager is the page: its tile is the page's own name, first. The other parts are
	-- tabOf it, no line in the left list and no card: the manager's buttons open them by name,
	-- and the old names still open them: favorites, the last page, /cine find, What's new.)
	canvas.hubTabs = {}
	if managerTab then
		PARTS[1].name = "Addon Loaded" -- (the old Loaded grid: "Advanced Frames" is the manager now)
		canvas.hubTabs[1] = { name = PARTS[managerTab].name, icon = PARTS[managerTab].icon, label = "Addons",
			onSelect = function() ShowPart(managerTab) end }
		for i, part in ipairs(PARTS) do
			if i ~= managerTab then
				canvas.hubTabs[#canvas.hubTabs + 1] = { name = part.name, icon = part.icon, label = part.label,
					own = true, tabOf = "Advanced Frames", onSelect = function() ShowPart(i) end }
			end
		end
	else
		for i, part in ipairs(PARTS) do
			canvas.hubTabs[i] = { name = part.name, icon = part.icon, label = part.label, own = i > 1 or nil,
				onSelect = function() ShowPart(i) end }
		end
	end
	-- (A part picked from inside the page (the settings search, /cine find):
	-- its icon picked, which shows it.)
	local function PickTab(i)
		ns.ShowHubPage(PARTS[i].name)
		if tab ~= i then ShowPart(i) end
	end
	-- (Everything below is made the first time the page is needed, not at
	-- login: lazyPages, 2026-11-22: 3.5 MB and 48 ms of the login build,
	-- Tools/lazy-pages-plan.md. Not indented a step more, to keep the change small.)
	local function MakeBody()
	tabsPanel:SetPoint("TOPLEFT", holder, "TOPLEFT")
	tabsPanel:SetSize(PANEL_W, 1)
	box:SetPoint("TOPLEFT", tabsPanel, "TOPLEFT", 0, -6)
	supportPanel = ns.BuildSupportFilesPanel(box, PANEL_W - 16)
	supportPanel.onResize = function()
		Layout()
		FitContentHeight(content)
	end
	ns.WatchFrameLinks(function()
		if tab == 4 and box:IsVisible() then supportPanel.onResize() end
	end)
	-- Scan frames (UI/FrameScan.lua): the census's list, with a tick to turn a frame on.
	scanPanel = ns.BuildFrameScanPanel(box, PANEL_W - 16)
	scanPanel.onResize = function()
		Layout()
		FitContentHeight(content)
	end
	if managerTab then
		managerPanel = ns.BuildAddonsPanel(box, PANEL_W - 16)
		managerPanel.onResize = scanPanel.onResize
		-- (Load on the Find frames view: the Loaded page's custom rows read again)
		ns.AddonsPage.refreshExtras = function() RefreshExtras() end
	end

	local LABEL_WIDTH, ROW_HEIGHT, INDENT = THIRD_PARTY_LABEL_WIDTH, 24, 18
	local COLUMNS = THIRD_PARTY_COLUMNS
	-- The columns' headings, placed by Layout at the top.
	local headings = CreateFrame("Frame", nil, box)
	headings:SetSize(LABEL_WIDTH + ns.GridWidth(THIRD_PARTY_LAYOUT), FRAME_HEADING_HEIGHT)
	ns.GridHeadings(ns.GRID_KIT, headings, headings, LABEL_WIDTH, THIRD_PARTY_LAYOUT)

	-- A row per installed addon: CineMode (ticked: left alone, so shown), then
	-- the Standard Frames page's columns. Made once, placed by Layout. (The
	-- ticks belong to the page itself, for its Reset.)
	local rows = {}
	local function MakeRow(known)
		local row = { known = known }
		row.label = Label(box, "GameFontHighlight", known.short or known.label)
		row.label:SetWidth(LABEL_WIDTH - INDENT)
		row.label:SetJustifyH("LEFT")
		row.label:SetWordWrap(false)
		row.hover = ns.LabelHover(box, row.label) -- (its full name while cut short)
		local item = "addon:" .. known.key
		-- (For the page's Reset: just its rows of the shared lists.)
		for c = 2, #COLUMNS do
			RecordKey(content, COLUMNS[c][3])
			RecordRow(content, COLUMNS[c][3], item)
		end
		for _, list in ipairs({ "calmShow" }) do
			RecordKey(content, list)
			RecordRow(content, list, item)
		end
		-- Always: the addon's frames left alone (its switch off), greying the rest.
		local function Key() return item end
		local function SetAlways(value) ns.SetAddonFramesOn(known.key, not value) end
		local parts = ns.ListRowParts(Key, COLUMNS, nil, SetAlways)
		row.grid = ns.GridRow(ns.GRID_KIT, box, LABEL_WIDTH, THIRD_PARTY_LAYOUT, {
			band = 1, dot = true,
			dotInfo = function() return ns.AddonFightLines(known.key) end, -- (Conflicts.lua)
			enabled = function() return not row.unloaded end, -- (greyed on the Not running tab)
			always = { isOn = function() return not ns.IsAddonFramesOn(known.key) end, set = SetAlways,
				tip = (L["Show %s the whole time in CineMode.%s"]):format(known.about,
				known.note and " " .. known.note or "") },
			menus = parts.menus,
			rule = { key = Key, label = function() return known.label end, grid = parts.grid,
				words = parts.words, apply = parts.apply },
		})
		return row
	end
	for _, known in ipairs(ns.ADDON_FRAMES) do
		if ns.AddOnInstalled(known.addon) then
			rows[#rows + 1] = MakeRow(known)
		end
	end

	StaticPopupDialogs.CINEMATIC_SUPPORT_RELOAD = {
		text = L["Switching an addon's support on or off counts after a reload. Reload now?"],
		button1 = RELOADUI or L["Reload"], button2 = L["Later"],
		OnAccept = function() ns.Reload() end, cineReload = 1,
		timeout = 0, whileDead = true, hideOnEscape = true,
	}
	-- A row per installed addon supported with no frames of its own (Support/,
	-- ns.ADDON_NOTES): its name and, across the columns, what's done for it.
	local notes = {}
	for _, note in ipairs(ns.ADDON_NOTES) do
		if ns.AddOnInstalled(note.addon) then
			local row = { note = note }
			row.frame = CreateFrame("Frame", nil, box)
			row.frame:SetSize(LABEL_WIDTH + ns.GridWidth(THIRD_PARTY_LAYOUT), ROW_HEIGHT)
			row.label = Label(row.frame, "GameFontHighlight", "")
			row.label:SetPoint("TOPLEFT", 0, -5)
			row.label:SetWidth(LABEL_WIDTH - INDENT)
			row.label:SetJustifyH("LEFT")
			row.label:SetWordWrap(false)
			row.frame.fullLabel = row.label -- (its full name over the tip while cut short)
			row.works = Label(row.frame, "GameFontDisable", "")
			row.works:SetPoint("TOPLEFT", LABEL_WIDTH, -5)
			Tooltip(row.frame, "")
			-- Its support on or off, in the Always column (only with setup code:
			-- a note alone has nothing to switch off). Counts after a /reload.
			if ns.HasAddonSetup(note.addon) then
				local addon = note.addon
				local supportBox = ns.SkinCheck(CreateFrame("CheckButton", nil, row.frame, "UICheckButtonTemplate"))
				supportBox:SetSize(26, 26)
				supportBox:SetPoint("LEFT", LABEL_WIDTH + (ns.GRID_ALWAYS_W - 26) / 2, 0)
				row.works:ClearAllPoints()
				row.works:SetPoint("TOPLEFT", LABEL_WIDTH + ns.GRID_ALWAYS_W + ns.GRID_GAP, -5)
				supportBox:SetScript("OnClick", function(self)
					local off = ns.GetDB().addonSupportOff
					off[addon] = not self:GetChecked() or nil
					row.works:SetAlpha(off[addon] and 0.5 or 1)
					ns.ShowPopup("CINEMATIC_SUPPORT_RELOAD")
				end)
				Tooltip(supportBox, L["Turns Cinematic's support for this addon on or off after a reload."])
				row.support = supportBox
			end
			notes[#notes + 1] = row
		end
	end

	local sectionBands, suiteHeaders = {}, {}
	-- Which sections are open, as on the Standard Frames page: a band each,
	-- clicked to open or close it (Not installed starts closed).
	local bandSections = {
		loaded = { id = "Advanced Frames/loaded", open = true },
		installed = { id = "Advanced Frames/installed", open = true },
		missing = { id = "Advanced Frames/missing", open = false },
	}
	local missingNote = Label(box, "GameFontHighlightSmall", "")
	missingNote:SetWidth(560)
	missingNote:SetJustifyH("LEFT")
	missingNote:SetJustifyV("TOP")

	-- The Default row, first under the headings: what a frame you add, or an
	-- addon you install later, starts with (ns.ApplyExtraDefault,
	-- ns.DefaultNewAddons), and Copy to all to give it to every row now.
	local defaultRow = CreateFrame("Frame", nil, box)
	defaultRow:SetSize(LABEL_WIDTH + ns.GridWidth(THIRD_PARTY_LAYOUT), ROW_HEIGHT)
	local defaultName = Label(defaultRow, "GameFontNormal", L["Default"])
	defaultName:SetPoint("LEFT", 0, 0)
	StaticPopupDialogs.CINEMATIC_EXTRA_COPY_ALL = {
		text = L["Give every addon's frames the Default row's settings?"],
		button1 = YES, button2 = NO,
		OnAccept = function()
			ns.CopyExtraDefaultToAll()
			RefreshExtras()
			Refresh()
		end,
		timeout = 0, whileDead = true, hideOnEscape = true,
	}
	local copyAll = ns.PanelButton(defaultRow)
	copyAll.keepWidth = true -- (sized below, within the room left of the name: grown, it cut "По умолчанию", run q501f)
	copyAll:SetPoint("RIGHT", defaultRow, "LEFT", LABEL_WIDTH - 6, 0)
	copyAll:SetText(L["Copy to all"])
	-- (as wide as its words, growing left toward Default: "Auf alle kopieren"
	-- ran past its 80 into the Always column; never over the Default name)
	do
		local words = tonumber(copyAll:GetFontString() and copyAll:GetFontString():GetUnboundedStringWidth()) or 0
		local room = LABEL_WIDTH - 6 - (tonumber(defaultName:GetUnboundedStringWidth()) or 0) - 8
		copyAll:SetSize(math.max(80, math.min(room, math.ceil(words) + 16)), 20)
	end
	Tooltip(copyAll, L["Gives every row on this page the Default row's settings."])
	copyAll:SetScript("OnClick", function() ns.ShowPopup("CINEMATIC_EXTRA_COPY_ALL") end)
	local function DefaultKey() return ns.EXTRA_DEFAULT_KEY end
	local function SetDefaultAlways(value) ns.GetDB().addonDefaultAlways = value end
	RecordKey(content, "addonDefaultAlways", L["Custom frames"])
	for c = 2, #COLUMNS do
		RecordKey(content, COLUMNS[c][3])
		RecordRow(content, COLUMNS[c][3], ns.EXTRA_DEFAULT_KEY, L["Custom frames"])
	end
	for _, list in ipairs({ "calmShow", "frameRules" }) do
		RecordKey(content, list)
		RecordRow(content, list, ns.EXTRA_DEFAULT_KEY, L["Custom frames"])
	end
	local defaultParts = ns.ListRowParts(DefaultKey, COLUMNS, nil, SetDefaultAlways)
	local defaultGrid = ns.GridRow(ns.GRID_KIT, defaultRow, LABEL_WIDTH, THIRD_PARTY_LAYOUT, {
		band = 1,
		always = { isOn = function() return ns.GetDB().addonDefaultAlways end, set = SetDefaultAlways,
			tip = L["Addons you install later always show in CineMode to start with."] },
		menus = defaultParts.menus,
		rule = { key = DefaultKey, label = function() return L["Default"] end, grid = defaultParts.grid,
			words = defaultParts.words, apply = defaultParts.apply },
	})
	defaultGrid:SetPoint("LEFT", defaultRow, "LEFT", LABEL_WIDTH, 0)

	-- The tools for adding frames (the search box, then add mode's button;
	-- made below), at the top.
	local tools = CreateFrame("Frame", nil, box)
	-- (The settings search and /cine find reach its tab's tools from any tab:
	-- finding one picks the tab. Smart Find's the same, below.)
	tools.searchAlways = true
	tools.openSection = function() PickTab(2) end
	tools:SetSize(LABEL_WIDTH + ns.GridWidth(THIRD_PARTY_LAYOUT), 30)

	local function SectionBandFor(key, title)
		local holder = sectionBands[key]
		if not holder then
			holder = CreateFrame("Frame", nil, box)
			-- (The band hangs 18 left of its frame: placed 18 in, it stays in the box.)
			holder:SetSize(box:GetWidth() - 18, BAND_HEIGHT)
			holder.nameRow = SectionBand(holder, title, function()
				SectionState.Save(bandSections[key], not bandSections[key].open)
				Layout()
				FitContentHeight(content)
			end)
			sectionBands[key] = holder
		end
		holder.nameRow.title:SetText(title) -- (translated once the language is known)
		holder.nameRow:SetOpen(SectionState.Restore(bandSections[key]))
		return holder
	end

	-- An addon's header: + or - and its name, with how many rows it has.
	local function SuiteHeader(suite)
		local header = suiteHeaders[suite]
		if not header then
			header = CreateFrame("Button", nil, box)
			header:SetSize(LABEL_WIDTH, ROW_HEIGHT)
			header.icon = header:CreateTexture(nil, "ARTWORK")
			header.icon:SetSize(14, 14)
			header.icon:SetPoint("LEFT", 0, 0)
			header.text = header:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
			header.text:SetPoint("LEFT", header.icon, "RIGHT", 4, 0)
			header:SetHighlightTexture("Interface\\Buttons\\UI-PlusButton-Hilight", "ADD")
			header:GetHighlightTexture():SetAllPoints(header.icon)
			header:SetScript("OnClick", function()
				local closed = ns.GetDB().addonGroupsClosed
				closed[suite] = not closed[suite] or nil
				Layout()
				FitContentHeight(content)
			end)
			Tooltip(header, L["Click to show or hide its parts."])
			suiteHeaders[suite] = header
		end
		return header
	end

	Layout = function()
		local db = ns.GetDB()
		local y = 0
		local function Place(region, x, height)
			region:ClearAllPoints()
			region:SetPoint("TOPLEFT", box, "TOPLEFT", x, -y)
			region:Show()
			y = y + height
		end
		for _, holder in pairs(sectionBands) do holder:Hide() end
		for _, header in pairs(suiteHeaders) do header:Hide() end
		for _, row in ipairs(rows) do
			row.label:Hide()
			row.hover:Hide()
			row.grid:Hide()
		end
		for _, row in ipairs(extraRows) do row:Hide() end
		for _, region in ipairs({ tools, headings, defaultRow, smart, foundHead, noneFound, missingNote, supportPanel, scanPanel }) do
			region:Hide()
		end
		-- (Left up while it's the part shown: hiding it drops the cursor out of its search box at every letter.)
		if managerPanel and tab ~= managerTab then managerPanel:Hide() end
		-- (Any part but the manager: a way back to it first.)
		if managerPanel then
			if not backBtn then
				backBtn = ns.AddonsPage.BackButton(box, function()
					local from = ns.AddonsPage.partFrom -- (a part opened from the Dev hub's tools page goes back there)
					ns.AddonsPage.partFrom = nil
					if from then ns.OpenOptions(from) else ns.ShowHubPage("Advanced Frames") end -- (the Dev hub's page: not this hub's tab)
				end)
				ns.AddonsPage.backButton = backBtn -- (the tests click it)
			end
			backBtn:Hide()
			backBtn:SetLabel(ns.AddonsPage.partFrom and "< Dev tools" or "< " .. L["Addons"])
			if tab ~= managerTab then Place(backBtn, 0, 34) end
		end
		for _, row in ipairs(foundRows) do row:Hide() end
		for _, row in ipairs(notes) do row.frame:Hide() end
		local function Fit()
			box:SetHeight(math.max(1, y))
			tabsPanel:SetHeight(y + 20)
			holder:SetHeight(tabsHeight + y + 20)
		end

		-- Find frames: the search and Hover Find, Smart Find, and what it found.
		if tab == 2 then
			Place(tools, 0, 30)
			smart:SetHeight(smart.Height()) -- (a frame with no height draws nothing in it)
			Place(smart, 0, smart:GetHeight())
			if foundCount > 0 then
				Place(foundHead, 0, 18)
				for i = 1, foundCount do Place(foundRows[i], 0, ROW_HEIGHT) end
			else
				Place(noneFound, 0, noneFound:GetStringHeight() + 6)
			end
			Fit()
			return
		end

		-- Scan frames: the census's list.
		if tab == 5 then
			Place(scanPanel, 0, scanPanel.Refresh())
			Fit()
			return
		end

		-- Addons manager: UI/AddonsPage.lua.
		if managerTab and tab == managerTab and managerPanel then
			Place(managerPanel, 0, managerPanel.Refresh())
			Fit()
			return
		end

		-- Support files: the clashes to pick, and what each addon replaces.
		if tab == 4 then
			Place(supportPanel, 0, supportPanel.Refresh())
			Fit()
			return
		end

		-- Loaded and Not running: the headings (and on Loaded, the Default row).
		Place(headings, 0, FRAME_HEADING_HEIGHT + 4)
		if tab == 1 then
			Place(defaultRow, 0, ROW_HEIGHT)
		end
		local band = 1

		local function PlaceRow(row, label)
			row.label:SetText(label)
			row.label:ClearAllPoints()
			row.label:SetPoint("TOPLEFT", box, "TOPLEFT", INDENT, -y - 5)
			row.label:Show()
			row.hover:Show()
			band = band + 1
			row.grid:SetBand(band)
			row.grid:ClearAllPoints()
			row.grid:SetPoint("TOPLEFT", box, "TOPLEFT", LABEL_WIDTH, -y)
			row.grid:Show()
			y = y + ROW_HEIGHT
		end

		local lastOpen = true
		local function Band(key, title)
			y = y + (y > 0 and (lastOpen and 12 or 6) or 0)
			Place(SectionBandFor(key, title), 18, BAND_HEIGHT)
			lastOpen = bandSections[key].open
			if lastOpen then
				y = y + 6
			end
			return lastOpen
		end

		-- The groups: by suite, else by addon; the frames you added and the
		-- found ones under their addon's (that addon's suite's, for a suite's
		-- part; the main addon's, for a module named after it:
		-- SilverDragon_History), the rest under Other frames (key "").
		local suiteOf = {}
		for _, known in ipairs(ns.ADDON_FRAMES) do
			if known.suite then suiteOf[known.addon] = known.suite end
		end
		local function GroupOf(addon)
			if not addon then return "" end
			if suiteOf[addon] then return suiteOf[addon] end
			for _, suite in pairs(suiteOf) do
				if addon:sub(1, #suite) == suite then return suite end
			end
			local main = addon:match("^(.-)_")
			if main and main ~= "" and ns.AddOnInstalled(main) then
				return GroupOf(main)
			end
			return addon
		end
		local groups, order = {}, {}
		local function Group(key)
			local group = groups[key]
			if not group then
				group = { key = key, rows = {}, notes = {}, extras = {}, loaded = false }
				groups[key] = group
				order[#order + 1] = group
			end
			return group
		end
		for _, row in ipairs(rows) do
			local group = Group(row.known.suite or row.known.addon)
			group.rows[#group.rows + 1] = row
			group.loaded = group.loaded or ns.AddOnLoaded(row.known.addon)
			group.title = group.title or row.known.suite
		end
		for _, row in ipairs(notes) do
			local group = Group(GroupOf(row.note.addon)) -- (a suite's part's under the suite)
			group.notes[#group.notes + 1] = row
			group.loaded = group.loaded or ns.AddOnLoaded(row.note.addon)
			group.title = group.title or row.note.label
		end
		for i = 1, content.extraCount or 0 do
			local row = extraRows[i]
			local addon = row.item.addon
			local group = Group(GroupOf(addon))
			group.extras[#group.extras + 1] = row
			group.loaded = group.loaded or not addon or ns.AddOnLoaded(addon)
		end
		-- Its name: the suite's, its one supported row's ("Deadly Boss Mods"),
		-- the addon's own title, or its folder's.
		local getInfo = C_AddOns and C_AddOns.GetAddOnInfo or GetAddOnInfo
		for _, group in ipairs(order) do
			if group.key == "" then
				group.title = L["Other frames"]
			elseif not group.title and #group.rows == 1 then
				group.title = group.rows[1].known.label
			elseif not group.title then
				local title = getInfo and select(2, getInfo(group.key))
				-- (Without colors, bracketed bits and a version at the end:
				-- "Titan Panel [_Core_] 9.3.5" is Titan Panel.)
				title = type(title) == "string" and title:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
					:gsub("%b[]", ""):gsub("%b<>", ""):gsub("%s+v?%d[%d%.]*%s*$", ""):gsub("%s+", " ")
					:match("^%s*(.-)%s*$") or ""
				group.title = title ~= "" and title or group.key
			end
		end
		table.sort(order, function(a, b)
			if (a.key == "") ~= (b.key == "") then return b.key == "" end
			return a.title:lower() < b.title:lower()
		end)

		-- A supported row's name under its addon's: without the addon's name
		-- ("Data Bars"), else what it fades ("Its meter windows").
		local function RowName(known, title)
			local label = known.label
			if label:sub(1, #title + 1) == title .. " " then -- utf8: ascii (a prefix test)
				label = label:sub(#title + 2)
			elseif label == title then
				label = known.about or label
			end
			return ns.UpperFirst(label)
		end

		local function PlaceGroup(group)
			local header = SuiteHeader(group.key)
			local closed = db.addonGroupsClosed[group.key]
			header.icon:SetTexture(closed and "Interface\\Buttons\\UI-PlusButton-Up"
				or "Interface\\Buttons\\UI-MinusButton-Up")
			header.text:SetText(("%s |cff808080(%d)|r"):format(group.title, #group.rows + #group.notes + #group.extras))
			Place(header, 0, ROW_HEIGHT)
			if closed then
				return
			end
			-- (Texts read now: they're translated once the language is known.)
			for _, row in ipairs(group.notes) do
				row.label:SetText(row.note.label)
				row.works:SetText(row.note.works)
				if row.support then
					local on = ns.AddonSupportOn(row.note.addon)
					row.support:SetChecked(on)
					row.works:SetAlpha(on and 1 or 0.5)
				end
				Tooltip(row.frame, row.note.about)
				Place(row.frame, INDENT, ROW_HEIGHT)
			end
			-- (An addon that isn't loaded: its rows greyed, nothing to fade yet.)
			local unloaded = not group.loaded
			for _, row in ipairs(group.rows) do
				PlaceRow(row, RowName(row.known, group.title))
				row.unloaded = unloaded
				row.label:SetAlpha(unloaded and 0.5 or 1)
				row.grid:Refresh()
			end
			for _, row in ipairs(group.extras) do
				band = band + 1
				row.grid:SetBand(band)
				Place(row, 0, ROW_HEIGHT)
				row.unloaded = unloaded
				row.text:SetAlpha(unloaded and 0.5 or 1)
				row.grid:Refresh()
			end
		end

		if tab == 1 then
			y = y + 6
			for _, group in ipairs(order) do
				if group.loaded then PlaceGroup(group) end
			end
		else
			local wanted = {}
			for _, group in ipairs(order) do
				if not group.loaded then wanted[#wanted + 1] = group end
			end
			if #wanted > 0 and Band("installed", L["Installed, not loaded"]) then
				for _, group in ipairs(wanted) do PlaceGroup(group) end
			end
		end

		-- The rest supported, by name (a suite once).
		local missing, listed = {}, {}
		for _, known in ipairs(ns.ADDON_FRAMES) do
			local name = known.suite or known.label
			if not ns.AddOnInstalled(known.addon) and not listed[name] then
				listed[name] = true
				missing[#missing + 1] = name
			end
		end
		for _, note in ipairs(ns.ADDON_NOTES) do
			if not ns.AddOnInstalled(note.addon) then
				missing[#missing + 1] = note.label
			end
		end
		if tab == 3 and #missing > 0 and Band("missing", L["Not installed"]) then
			missingNote:SetText("|cff808080" .. L["Also supported, when installed: %s"]:format(table.concat(missing, ", ")) .. "|r")
			Place(missingNote, 0, missingNote:GetStringHeight() + 4)
		end
		Fit()
	end
	content.Layout = Layout

	-- The Find frames tab's Smart Find: what it is, its background tick, and
	-- a button to run it for a while, up by Hover Find (counting down on it).
	smart = CreateFrame("Frame", nil, box)
	smart.searchAlways = true
	smart.openSection = tools.openSection
	smart:SetWidth(PANEL_W - 16)
	local smartTitle = Label(smart, "GameFontNormal", L["Smart Find"])
	smartTitle:SetPoint("TOPLEFT", 0, -6)
	local background = Check(content, "smartFindBackground", L["Look in the background"],
		L["Smart Find looks for new addons' frames in the background for a while."])
	background:SetParent(smart) -- (its setting recorded on the page, for its Reset)
	background:SetPoint("TOPLEFT", smartTitle, "BOTTOMLEFT", -4, -6)
	if managerPanel then -- (Find frames is a view of the Addons page: at its foot, placed by its Refresh)
		background:SetParent(ns.AddonsPage.findView)
		ns.AddonsPage.background = background
	end
	local runButton = ns.PanelButton(tools)
	runButton:SetSize(120, 22)
	runButton:SetPoint("TOPLEFT", tools, "TOPLEFT", 384, -3) -- (right of Hover Find and its spinner)
	Tooltip(runButton, L["Looks for other addons' frames that nothing fades yet."])
	local function ShowRun()
		local left = ns.SmartFindLeft()
		runButton:SetText(left and ("%s (%ds)"):format(L["Stop"], left) or L["Smart Find"])
	end
	runButton:SetScript("OnClick", function()
		if ns.SmartFindLeft() then
			ns.StopSmartFind()
			return
		end
		ns.StartSmartFind(function()
			ShowRun()
			if canvas:IsVisible() and tab == 2 then RefreshFound() end
		end)
	end)
	ShowRun()
	smart.Height = function()
		return 6 + smartTitle:GetStringHeight() + 6 + 26 + 12
	end

	-- What it found: the frame, its addon, the row it'd follow, and Add
	-- (ns.AdoptFoundFrame: onto the Loaded tab, faded).
	-- (The texts stop short of Add: their hover areas took its clicks.)
	local FIND_ADD_W = 80
	-- (A found frame whose addon isn't loaded now stays off this list: its row,
	-- if it has one, is on the Not running tab, and it's back with the addon.)
	local function FoundListed(known)
		return not known.dismissed and (not known.addon or ns.AddOnLoaded(known.addon))
	end
	local FIND_NAME_W, FIND_ADDON_X, FIND_ADDON_W, FIND_GUESS_X = 220, 230, 150, 390
	local FIND_GUESS_W = math.max(60, PANEL_W - 16 - FIND_ADD_W - 16 - FIND_GUESS_X)
	foundHead = CreateFrame("Frame", nil, box)
	foundHead:SetSize(PANEL_W - 16, 18)
	for _, column in ipairs({ { L["Frame"], 0 }, { L["Addon"], FIND_ADDON_X }, { L["Guess"], FIND_GUESS_X } }) do
		local heading = Label(foundHead, "GameFontNormalSmall", column[1])
		heading:SetPoint("LEFT", column[2], 0)
	end
	-- Add all: on Smart Find's button line, over the Add column, every found
	-- frame not added yet (Hover Find's picks still going aren't on the list
	-- yet: left out).
	local addAll = ns.PanelButton(smart)
	addAll:SetSize(FIND_ADD_W, 22)
	addAll:SetPoint("RIGHT", smart, "RIGHT", -4, 0)
	addAll:SetPoint("TOP", background, "TOP", 0, -2)
	addAll:SetText(L["Load all"])
	Tooltip(addAll, L["Does what Load does for every frame on this list that isn't loaded yet."])
	foundHead.addAll = addAll
	addAll:SetScript("OnClick", function()
		local db = ns.GetDB()
		local names = {}
		for name, known in pairs(db.foundFrames) do
			if FoundListed(known) and not db.extraFrames[name] and not ns.JoinedRow(name) then names[#names + 1] = name end
		end
		for _, name in ipairs(names) do ns.AdoptFoundFrame(name, true) end
		RefreshExtras()
		RefreshFound()
	end)
	noneFound = Label(box, "GameFontDisableSmall", L["Nothing found yet. Smart Find looks at what's on screen: " ..
		"run it while the frames you want are showing."])
	noneFound:SetWidth(PANEL_W - 40)
	noneFound:SetJustifyH("LEFT")
	local function FoundRow(i)
		local row = foundRows[i]
		if row then return row end
		row = CreateFrame("Frame", nil, box)
		row:SetSize(PANEL_W - 16, ROW_HEIGHT)
		local function Text(x, width, font)
			local text = Label(row, font, "")
			text:SetPoint("LEFT", x, 0)
			text:SetWidth(width)
			text:SetJustifyH("LEFT")
			text:SetWordWrap(false)
			ns.LabelHover(row, text) -- (its full text while cut short)
			return text
		end
		row.name = Text(0, FIND_NAME_W, "GameFontHighlight")
		row.addon = Text(FIND_ADDON_X, FIND_ADDON_W, "GameFontHighlightSmall")
		row.guess = Text(FIND_GUESS_X, FIND_GUESS_W, "GameFontHighlightSmall")
		row.add = ns.PanelButton(row)
		row.add:SetSize(FIND_ADD_W, 22)
		row.add:SetPoint("RIGHT", -4, 0)
		row.add:SetFrameLevel(row:GetFrameLevel() + 5) -- (over the texts' hover areas)
		row.add:SetText(L["Load"])
		Tooltip(row.add, L["Puts it on All frames, under its addon, with the Default row's settings."])
		row.add:SetScript("OnClick", function()
			ns.AdoptFoundFrame(row.name.frameName)
			RefreshExtras()
			RefreshFound()
		end)
		row.added = Label(row, "GameFontDisableSmall", L["Loaded"])
		row.added:SetPoint("RIGHT", -14, 0)
		foundRows[i] = row
		return row
	end
	RefreshFound = function()
		local db = ns.GetDB()
		local names = {}
		for name, known in pairs(db.foundFrames) do
			if FoundListed(known) then names[#names + 1] = name end
		end
		-- (Hover Find's picks so far, at the top: on the list once it stops.)
		local picking = {}
		if ns.addModeToList then
			for _, name in ipairs(ns.GetPickedFrames()) do
				if not db.foundFrames[name] then picking[#picking + 1] = name end
			end
		end
		-- (Ones still to load first, then by name, numbers in order: Raid2
		-- before Raid10, as the numbers padded to the same length.)
		local function Key(name)
			return (name:lower():gsub("%d+", function(digits)
				return #digits < 10 and ("0"):rep(10 - #digits) .. digits or digits
			end))
		end
		table.sort(names, function(a, b)
			local loadedA, loadedB = db.extraFrames[a] and true or false, db.extraFrames[b] and true or false
			if loadedA ~= loadedB then return loadedB end
			return Key(a) < Key(b)
		end)
		for i, name in ipairs(picking) do
			local row = FoundRow(i)
			row.name.frameName = name
			row.name:SetText("|cffffd100" .. name .. "|r")
			row.addon:SetText(ns.FrameAddon(name) or "?")
			row.guess:SetText("|cff808080(" .. L["picked"] .. ")|r")
			row.add:Hide()
			row.added:Hide()
		end
		local toAdd = 0
		local ask = {}
		for _, name in ipairs(names) do ask[name] = true end
		local held = ns.HeldRows(ask) -- (boxes holding other rows' frames: they join that row, or can't be added)
		for n, name in ipairs(names) do
			local i = #picking + n
			local known, row = db.foundFrames[name], FoundRow(i)
			local unnamed = name:sub(1, #ns.UNNAMED_PREFIX) == ns.UNNAMED_PREFIX
			row.name.frameName = name
			row.name:SetText(unnamed and ("%s (%d)"):format(L["Its unnamed frames"], known.count or 0) or name)
			row.addon:SetText(known.addon or "?")
			local joins, says = ns.HeldSays(name, held[name])
			row.guess:SetText(says or ns.RowLabel(known.follow) or L["Own row"])
			local added = (db.extraFrames[name] or ns.JoinedRow(name)) and true or false
			local canAdd = not added and joins ~= false
			row.add:SetShown(canAdd)
			row.added:SetShown(added)
			if canAdd then toAdd = toAdd + 1 end
		end
		foundHead.addAll:SetShown(toAdd > 0)
		foundCount = #picking + #names
		Layout()
		FitContentHeight(content)
	end
	SetSection(content, L["Custom frames"]) -- (what's below: the custom frames' tools)

	-- Add mode (/cine add mode): pick up frames by hovering, then fade them all.
	local addMode = ns.PanelButton(tools)
	addMode:SetSize(120, 22)
	addMode:SetPoint("TOPLEFT", tools, "TOPLEFT", 232, -3) -- (right of the search box)
	Tooltip(addMode, L["Hover over frames, then click Stop to add them to the list."])
	addMode:SetScript("OnClick", function() ns.ToggleAddMode(true) end)
	-- A spinner beside it while it's on, to show it's still watching the mouse.
	local spinner = addMode:CreateTexture(nil, "OVERLAY")
	spinner:SetTexture("Interface\\COMMON\\StreamCircle")
	spinner:SetSize(20, 20)
	spinner:SetPoint("LEFT", addMode, "RIGHT", 6, 0)
	spinner:SetVertexColor(0.3, 1, 0.3)
	local spin = spinner:CreateAnimationGroup()
	local turn = spin:CreateAnimation("Rotation")
	turn:SetDegrees(-360)
	turn:SetDuration(1)
	spin:SetLooping("REPEAT")

	-- Tinted green while it's on, in either menu look.
	local function ShowAddMode()
		local on = ns.IsAddModeOn()
		spinner:SetShown(on)
		if on then spin:Play() else spin:Stop() end
		addMode:SetText(on and L["Stop"] or L["Hover Find"])
		if on then addMode:SetSkinTint(0.3, 1, 0.3) else addMode:SetSkinTint(nil) end
	end
	content.addMode = addMode
	ShowAddMode()
	-- Kept up to date when /cine add mode turns it on or off.
	ns.OnAddModeChanged = function()
		ShowAddMode()
		if canvas:IsVisible() then
			RefreshExtras()
			RefreshFound()
		end
	end

	-- Or find them by name: other addons' frames not faded yet, matching what's
	-- typed (a frame's name or its addon's); hovering a match marks it on
	-- screen, clicking it fades it.
	local FIND_ROWS = 12
	local made, find = pcall(CreateFrame, "EditBox", nil, tools, "SearchBoxTemplate")
	if not made or not find then
		find = ns.SkinEditBox(CreateFrame("EditBox", nil, tools, "InputBoxTemplate"))
	end
	find:SetSize(215, 20)
	find:SetAutoFocus(false)
	find.searchSkip = true
	-- (In a step: the search box's art stands out past its left.)
	find:SetPoint("TOPLEFT", tools, "TOPLEFT", 5, -4)
	if find.Instructions then
		find.Instructions:SetText(L["Find frames by name or addon"])
	end
	Tooltip(find, L["Type part of a frame's or addon's name to find it."])

	local found = CreateFrame("Frame", nil, content)
	found.searchSkip = true
	found:SetPoint("TOPLEFT", find, "BOTTOMLEFT", -6, -2)
	found:SetWidth(420)
	found:SetFrameLevel(content:GetFrameLevel() + 20)
	found:EnableMouse(true)
	found:Hide()
	local border = found:CreateTexture(nil, "BACKGROUND")
	border:SetAllPoints()
	border:SetColorTexture(0.45, 0.38, 0.2, 1)
	local back = found:CreateTexture(nil, "BORDER")
	back:SetPoint("TOPLEFT", 1, -1)
	back:SetPoint("BOTTOMRIGHT", -1, 1)
	back:SetColorTexture(0.05, 0.05, 0.05, 0.97)

	local frames, matches, findRows, findOffset = nil, {}, {}, 0
	local DrawFound, UpdateFound
	local function FindRow(i)
		if findRows[i] then return findRows[i] end
		local row = CreateFrame("Button", nil, found)
		row:SetHeight(20)
		row:SetPoint("TOPLEFT", 4, -4 - (i - 1) * 20)
		row:SetPoint("RIGHT", -4, 0)
		local hl = row:CreateTexture(nil, "HIGHLIGHT")
		hl:SetAllPoints()
		hl:SetColorTexture(1, 1, 1, 0.1)
		row.text = Label(row, "GameFontHighlight")
		row.text:SetPoint("LEFT", 6, 0)
		row.text:SetPoint("RIGHT", -6, 0)
		row.text:SetWordWrap(false)
		row:SetScript("OnEnter", function(self)
			if self.entry and not ns.MarkFrame(self.entry.name) then
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				GameTooltip:SetText(L["Not on screen right now."], 1, 1, 1, 1, true)
				GameTooltip:Show()
			end
		end)
		row:SetScript("OnLeave", function()
			ns.MarkFrame(nil)
			GameTooltip:Hide()
		end)
		row:SetScript("OnClick", function(self)
			if not self.entry then return end
			ns.MarkFrame(nil)
			ns.NoteFoundFrame(self.entry.name) -- (on the list below, to add)
			RefreshExtras()
			RefreshFound()
			-- (It's off the matches now; the rest stay up, where they were, to
			-- pick the next.)
			local offset = findOffset
			UpdateFound()
			findOffset = math.max(0, math.min(offset, #matches - FIND_ROWS))
			DrawFound()
			if self:IsShown() and self.entry then ns.MarkFrame(self.entry.name) end
		end)
		findRows[i] = row
		return row
	end

	-- The matches from findOffset on; the mouse wheel scrolls through the rest.
	DrawFound = function()
		local shown = math.min(#matches - findOffset, FIND_ROWS)
		for i = 1, shown do
			local entry, row = matches[findOffset + i], FindRow(i)
			row.entry = entry
			row.text:SetText("|cffffd100" .. entry.name .. "|r" ..
				(entry.source and ("  |cff808080" .. entry.source .. "|r") or ""))
			row:Show()
		end
		local lines = shown
		local below = #matches - findOffset - shown
		if #matches == 0 or below > 0 then
			lines = lines + 1
			local row = FindRow(lines)
			row.entry = nil
			row.text:SetText(#matches == 0 and L["|cff808080Nothing found|r"] or
				("|cff808080" .. L["Scroll for %d more"]:format(below) .. "|r"))
			row:Show()
		end
		for i = lines + 1, #findRows do findRows[i]:Hide() end
		found:SetHeight(lines * 20 + 8)
	end
	found:EnableMouseWheel(true)
	found:SetScript("OnMouseWheel", function(_, delta)
		findOffset = math.max(0, math.min(findOffset - delta, #matches - FIND_ROWS))
		DrawFound()
	end)

	-- Names starting with what's typed first, then the shortest (an addon's
	-- main window before its parts).
	UpdateFound = function()
		local query = (find:GetText() or ""):match("^%s*(.-)%s*$"):lower()
		if query == "" then
			found:Hide()
			return
		end
		frames = frames or ns.FindAddableFrames()
		matches = {}
		local listed = ns.GetDB().foundFrames
		for _, entry in ipairs(frames) do
			local known = listed[entry.name]
			if entry.lower:find(query, 1, true) and not (known and not known.dismissed) then
				matches[#matches + 1] = entry
			end
		end
		table.sort(matches, function(a, b)
			local aStarts = a.lower:sub(1, #query) == query
			local bStarts = b.lower:sub(1, #query) == query
			if aStarts ~= bStarts then return aStarts end
			if #a.name ~= #b.name then return #a.name < #b.name end
			return a.name < b.name
		end)
		findOffset = 0
		DrawFound()
		found:Show()
	end
	find:HookScript("OnTextChanged", UpdateFound)
	-- A fresh look at the frames each time you start searching (addons make
	-- frames as they go).
	find:HookScript("OnEditFocusGained", function()
		frames = nil
		UpdateFound()
	end)
	find:HookScript("OnEscapePressed", function(self)
		self:SetText("")
		self:ClearFocus()
	end)
	canvas:HookScript("OnHide", function()
		found:Hide()
		ns.MarkFrame(nil)
	end)

	canvas:SetScript("OnShow", PageShown(function()
		if ns.GetDB() then
			if tab == 2 then ns.FindFoundFrames() end
			Layout()
			Refresh()
			RefreshExtras()
			RefreshFound()
		end
	end, content))
	end
	MakeExtras = lazyPages.Add(canvas, "Advanced Frames", MakeBody)
	canvas:Hide()
	RegisterSubpage(canvas, L["Advanced Frames"], L["Addon Frames"])
end

-- Sub-page: keybinds. The same bindings as Key Bindings > AddOns, with two
-- key slots each like Blizzard's page. heading: a header above that row.
local KEYBINDS = {
	{ action = "CINEMATIC_TOGGLE", common = true, label = L["Toggle CineMode"],
		tip = L["Turns CineMode on or off."] },
	{ action = "CINEMATIC_HIDEUI", common = true, label = L["Hide the UI"],
		tip = L["Hides the whole UI but keeps the CineMode effects."] },
	{ action = "CINEMATIC_SCREENSHOT", common = true, label = L["Take a CineShot"],
		tip = L["Takes a screenshot with the UI hidden."] },
	{ action = "CINEMATIC_TOGGLESETTINGS", common = true, label = L["Open settings"],
		tip = L["Opens or closes Cinematic's settings."] },
	{ action = "CINEMATIC_PINFRAME", common = true, label = L["Pin a frame"],
		tip = L["Press it with the mouse on a frame to keep it and its group up, whatever its rows say. Press again to let them go."] },
	{ action = "CINEMATIC_TOGGLELETTERBOX", show = function() return ns.ModuleLoaded("atmosphere") end, label = L["Letterbox bars"],
		tip = L["Shows or hides the letterbox bars."] },
	{ action = "CINEMATIC_TOGGLEEFFECTS", label = L["Visual effects"],
		tip = L["Turns the visual effects on or off."] },
	{ action = "CINEMATIC_HIDECURSOR", label = L["Hide the cursor"],
		tip = L["Hides the cursor until you move the mouse."] },
	{ action = "CINEMATIC_TOGGLETOOLTIPS", label = L["Tooltips"], find = L["Show or hide tooltips"], -- (find: its name in the search)
		tip = L["Turns the Tooltips page on or off (its Enable Page switch)."] },
	{ action = "CINEMATIC_STOPCAM", show = function() return ns.ModuleLoaded("cameras") end, label = L["Stop the camera"],
		tip = L["Stops whichever of Cinematic's cameras is running now, however it started."] },
	-- (ChatCam.lua: its code runs after this file loads, Modules.lua: asked as the page shows.)
	{ action = "CLICK CinematicChatTargetButton:LeftButton", show = function() return ns.ChatCamCommand ~= nil end,
		label = L["Target the last speaker"], tip = L["Targets the last NPC who spoke near you."] },
	-- (Its button only for who has it on, Core.lua; a key already set can still be cleared.)
	{ action = "CLICK CinematicQuestItemButton:LeftButton", show = function()
		return ns.ModuleLoaded("visions") and (ns.QuestRowShown("questItemButton")
			or GetBindingKey("CLICK CinematicQuestItemButton:LeftButton") ~= nil)
	end, label = L["Use the quest item"],
		tip = L["Uses the item on Quest Vision's quest item button, while it shows."] },
	{ action = "CINEMATIC_QUESTSENSE", show = function() return not ns.questSenseParked and ns.ModuleLoaded("visions") end, label = L["Quest Sense"],
		tip = L["Lights up nearby quest mobs and objects for a few seconds."] },
	-- (The keyboard map and the wheels are Quality of Life's: no rows with it
	-- left out, Modules.lua, 2026-12-05.)
	{ action = "CINEMATIC_KEYMAP", show = function() return ns.ModuleLoaded("qol") end, label = L["Keyboard map"],
		tip = L["Hold or tap to see what each key on your keyboard does."] },
	{ action = "CINEMATIC_RELOAD", label = L["Reload the UI"],
		tip = L["Reloads the UI."] },
}
ns.KEYBIND_ROWS = KEYBINDS -- (Settings > Keybinds, UI/SettingsPage.lua: common ones first, the rest under + More)
-- (No row here since 2026-12-25, the user: "no one uses the visions camera or scene keys": the visions'
-- and cameras' own keys (Bindings.xml keeps them: a key already set works, and the game's Key Bindings
-- lists them), the wheels' and Shoulder Cam's (on their pages), the scene keys (a trigger's Starts tab).)
-- Key groups (Frames.lua's db.keyGroups): the rows a group can hold, by
-- the Standard Frames page's tabs, for its frame picker: ns.FRAME_KEY_ROWS,
-- the rows a Mouseover group can hold (not the Highlight rows: game
-- settings, no frame). (Single frames had keys of their own before key
-- groups: those still work, and move into a group of their own at login,
-- Frames.lua; their names here for the "was bound to" line.)
do
	local HEADINGS = {
		{ "units", L["Unit frames"] }, { "prd", L["Personal Resource Display"] }, { "bars", L["Action bars"] },
		{ "combat", L["Timers"] }, { "cdm", L["Cooldown Manager"] }, { "swingtimer", L["Swing timer"] },
		{ "interface", L["Info and menus"] }, { "minimap", L["Minimap"] },
		{ "party", L["Party frames (not raid-style)"] }, { "raid", L["Raid frames"] },
		{ "rsparty", L["Party frames (raid-style)"] }, { false, L["Other"] },
	}
	local known = { highlight = true }
	for _, heading in ipairs(HEADINGS) do if heading[1] then known[heading[1]] = true end end
	ns.FRAME_KEY_ROWS = {}
	for _, heading in ipairs(HEADINGS) do
		local page = heading[1]
		local picks = { heading = heading[2] }
		ns.FRAME_KEY_ROWS[#ns.FRAME_KEY_ROWS + 1] = picks
		for _, item in ipairs(ns.HOVER_ROWS) do
			local itemPage = item.page
			if not (itemPage and known[itemPage]) then itemPage = false end
			if itemPage == page and itemPage ~= "highlight" then
				picks[#picks + 1] = item
			end
		end
	end
	for _, item in ipairs(ns.COMBAT_SHOW) do
		_G["BINDING_NAME_CLICK " .. ns.FRAME_KEY_BUTTON .. ":" .. item.key] = (L["Hide/show: %s"]):format(item.label)
	end
end

-- The Keybinds page's six tabs (till 2026-12-25: 1 General, 2 Wheels, 3 Visions, 4 Cameras, 5 Scene keys,
-- 6 Frames) each had a switch ("tabOn:Keybinds:<n>"): off, the keys on it do nothing (Bindings.xml asks
-- Cinematic_KeyOn; the frame keys' button asks too). The tabs are gone; one a player had off stays off till
-- the page's Turn keys back on button (ns.KeybindsOff, ns.TurnKeybindsOn). The secure buttons' keys (quest
-- item, target the speaker) can't be stopped from Lua: they always work; the wheels ask by themselves.
do
	local TAB = "tabOn:Keybinds:"
	local tabOf = {}
	for _, bind in ipairs(KEYBINDS) do tabOf[bind.action] = TAB .. 1 end
	for _, wheel in ipairs({ "Master", "Menu", "Marker", "WorldMarker", "Vision" }) do
		tabOf["CLICK Cinematic" .. wheel .. "WheelButton:LeftButton"] = TAB .. 2
	end
	tabOf.CINEMATIC_CAMWHEEL = TAB .. 2
	tabOf["CLICK CinematicQuestItemButton:LeftButton"], tabOf.CINEMATIC_QUESTSENSE = TAB .. 3, TAB .. 3
	for _, action in ipairs({ "CLICK CinematicChatTargetButton:LeftButton", "CINEMATIC_STOPCAM", "CINEMATIC_SHOULDERCAM",
		"CINEMATIC_MOUSELOOK" }) do tabOf[action] = TAB .. 4 end
	tabOf.CINEMATIC_PINFRAME, tabOf.CINEMATIC_TOGGLETOOLTIPS = TAB .. 6, TAB .. 6
	for n = 1, 6 do ns.DEFAULTS[TAB .. n] = true end
	function ns.KeybindTabKey(action)
		if tabOf[action] then return tabOf[action] end
		if type(action) ~= "string" then return nil end
		if action:find("^CINEMATIC_VISION_") then return TAB .. 3 end
		if action:find("^CINEMATIC_CAM_") then return TAB .. 4 end
		if action:find("^CINEMATIC_CUSTOMTRIGGER") then return TAB .. 5 end
		if action:find("^CLICK " .. ns.FRAME_KEY_BUTTON) then return TAB .. 6 end
	end
	function Cinematic_KeyOn(action)
		local key = ns.KeybindTabKey(action)
		local db = ns.GetDB()
		return not (key and db and db[key] == false)
	end
	-- Whether any of the old tabs is off, and all of them back on (the wheels told: ns.tabSwitchHooks).
	function ns.KeybindsOff()
		local db = ns.GetDB()
		for n = 1, 6 do
			if db and db[TAB .. n] == false then return true end
		end
		return false
	end
	function ns.TurnKeybindsOn()
		local db = ns.GetDB()
		for n = 1, 6 do db[TAB .. n] = true end
		if ns.tabSwitchHooks[TAB] then ns.tabSwitchHooks[TAB](true) end
	end
end
local IGNORED_KEYS = {
	LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true,
	LALT = true, RALT = true, LMETA = true, RMETA = true, UNKNOWN = true,
}
local MOUSE_KEYS = { MiddleButton = "BUTTON3", Button4 = "BUTTON4", Button5 = "BUTTON5" }
local keybindButtons = {}
local listening -- the slot button waiting for a key, if any

local function KeyText(key)
	return GetBindingText and GetBindingText(key) or key
end

local frameKeyLabels = {} -- (the key groups' names: "hidden" or "shown" after one forced by its key)
ns.frameKeyLabels = frameKeyLabels
local function RefreshKeybinds()
	for _, each in ipairs(frameKeyLabels) do
		local state = ns.FrameKeyState(each.key)
		each.label:SetText(state == "hide" and each.text .. " |cffff6060(" .. L["hidden"] .. ")|r"
			or state == "show" and each.text .. " |cff60ff60(" .. L["shown"] .. ")|r" or each.text)
	end
	for _, button in ipairs(keybindButtons) do
		-- (A Hover Group's slot: its action once it has a key id, else none.)
		local action = button.getAction and button.getAction() or button.action
		local key = action and select(button.slot, GetBindingKey(action))
		-- (The Pin row: the click holds one slot, the one key the other, the first it has.)
		local click = button.pinClickSlot and ns.db and ns.db.pinClick or nil
		if click then
			if button.slot == (ns.db.pinClickSlot or 2) then key = click
			else key = action and (GetBindingKey(action)) end
		end
		if button == listening then
			button:SetText(L["Press a key"])
		else
			-- (Words: a button that names itself, with or without its key: the Shoulder Cam's swap key.)
			button:SetText(type(button.Words) == "function" and button.Words(key and KeyText(key)) or key and KeyText(key) or L["|cff808080Not bound|r"])
		end
	end
end

ns.RefreshKeybindsPage = RefreshKeybinds -- (a frame's key pressed: its "hidden", Frames.lua)

local function StopListening()
	if listening then
		listening:EnableKeyboard(false)
		listening:UnlockHighlight()
		listening = nil
	end
	RefreshKeybinds()
end

-- Puts key (or nothing) in the button's slot, replacing what was there. The
-- game lists an action's keys in the order they were bound, so all of them
-- are unbound and bound again in slot order: binding just the new key would
-- add it at the end, and a key set in slot 1 would show up in slot 2. (A
-- slot with nothing before it takes the first free one.)
local function BindKey(button, key, slot)
	StopListening()
	if InCombatLockdown() then
		ns.Print(L["keybinds can't be changed in combat"])
		return
	end
	local action = button.getAction and button.getAction(key ~= nil) or button.action
	if not action then return end
	local keys = { GetBindingKey(action) }
	if key then
		local previous = GetBindingAction(key)
		if previous and previous ~= "" and previous ~= action then
			ns.Print(L["%s was bound to %s and now isn't"]:format(KeyText(key),
				_G["BINDING_NAME_" .. previous] or previous))
		end
	end
	for _, old in ipairs(keys) do
		SetBinding(old)
	end
	local wanted = {}
	slot = slot or button.slot
	for i = 1, math.max(#keys, slot) do
		if i == slot then
			wanted[#wanted + 1] = key -- (nil when clearing: adds nothing)
		elseif keys[i] and keys[i] ~= key then -- (the key moving here from the other slot)
			wanted[#wanted + 1] = keys[i]
		end
	end
	for _, k in ipairs(wanted) do
		SetBinding(k, action)
	end
	SaveBindings(GetCurrentBindingSet())
	RefreshKeybinds()
	if button.afterBind then button.afterBind() end -- (a Hover Group's card: its key chip reads again)
end

-- The Pin frame/group row's slots also take a mouse click (2026-12-23, Tools/click-pin-plan.md): a game binding
-- never runs over a frame, so a click chord (Middle, 4, 5, or Ctrl/Alt/Shift with Left or Right) is kept as
-- ns.db.pinClick and Frames.lua listens for it. It holds one slot (pinClickSlot), a key the other: setting
-- one in the click's slot lets the click go, the other slot keeps its key.
local function Bind(button, key)
	if not button.pinClickSlot or not ns.db or not ns.SetPinClick then return BindKey(button, key) end
	-- (A key in a fight: BindKey only says it can't, so the click it would replace stays.)
	if key and InCombatLockdown() and not ns.ParsePinClick(key) then return BindKey(button, key) end
	local action = button.action
	if key and ns.ParsePinClick(key) then
		StopListening()
		ns.SetPinClick(key, button.slot)
		-- (At most one key beside it, the first; bindings can't change in a fight, the page then shows the first.)
		local keys = { GetBindingKey(action) }
		if keys[2] and not InCombatLockdown() then
			SetBinding(keys[2])
			SaveBindings(GetCurrentBindingSet())
		end
		RefreshKeybinds()
		return
	end
	if ns.db.pinClick then
		if button.slot == (ns.db.pinClickSlot or 2) then
			local clickSlot = ns.db.pinClickSlot or 2
			ns.SetPinClick(false) -- (a key or a clear in the click's slot: the click goes, the key beside it stays)
			if not key then
				StopListening()
				return
			end
			local keys = { GetBindingKey(action) }
			if clickSlot == 1 and keys[1] and not InCombatLockdown() then
				-- (The new key first, the old one after, as the game lists keys in the order bound.)
				StopListening()
				SetBinding(keys[1])
				SetBinding(key, action)
				SetBinding(keys[1], action)
				SaveBindings(GetCurrentBindingSet())
				RefreshKeybinds()
				return
			end
		elseif key or select("#", GetBindingKey(action)) > 0 then
			return BindKey(button, key, 1) -- (the key's slot is the first, the click holds the other)
		end
	end
	return BindKey(button, key)
end

local function WithModifiers(key)
	if IsShiftKeyDown() then key = "SHIFT-" .. key end
	if IsControlKeyDown() then key = "CTRL-" .. key end
	if IsAltKeyDown() then key = "ALT-" .. key end
	return key
end

local function CreateKeybindButton(parent, action, slot)
	local button = ns.PanelButton(parent)
	button:SetSize(140, 22)
	button.action, button.slot = action, slot
	button:RegisterForClicks("AnyUp")
	button:SetScript("OnClick", function(self, mouseButton)
		if self == listening and MOUSE_KEYS[mouseButton] then
			Bind(self, WithModifiers(MOUSE_KEYS[mouseButton]))
		elseif self == listening and self.pinClickSlot and (mouseButton == "LeftButton" or mouseButton == "RightButton")
			and (IsShiftKeyDown() or IsControlKeyDown() or IsAltKeyDown()) then
			-- (The Pin row: Left or Right with Shift, Ctrl or Alt; a plain one still stops or clears.)
			Bind(self, WithModifiers(mouseButton == "LeftButton" and "BUTTON1" or "BUTTON2"))
		elseif mouseButton == "RightButton" then
			Bind(self, nil)
		elseif self == listening then
			StopListening()
		else
			StopListening()
			listening = self
			self:EnableKeyboard(true)
			self:LockHighlight()
			RefreshKeybinds()
		end
	end)
	button:SetScript("OnKeyDown", function(self, key)
		if key == "ESCAPE" then
			StopListening()
		elseif not IGNORED_KEYS[key] then
			Bind(self, WithModifiers(key))
		end
	end)
	-- Setting OnKeyDown turns keyboard input on, which would have every slot
	-- grab the next key pressed on this page; only the clicked one listens.
	button:EnableKeyboard(false)
	Tooltip(button, L["Click, then press a key; right-click to clear."])
	keybindButtons[#keybindButtons + 1] = button
	return button
end

ns.RefreshOptions = function() Refresh() end
-- Whether one of our settings pages is on the screen (our own canvases: the
-- game's settings window says nothing on Forever, its shown state secret).
function ns.OurSettingsShown()
	return next(ns.shownSettingsCanvases) ~= nil
end

-- Settings asked for in a fight that couldn't open: opened once it ends.
local openAfterFight = CreateFrame("Frame")
openAfterFight:SetScript("OnEvent", function(self)
	self:UnregisterEvent("PLAYER_REGEN_ENABLED")
	ns.OpenOptions(self.page)
end)
-- Settings opened in a fight with Forever's gamepad UI (no page picked then,
-- ns.OpenOptions): our page picked once it ends, if the window is still open.
local pickAfterFight = CreateFrame("Frame")
pickAfterFight:SetScript("OnEvent", function(self)
	self:UnregisterEvent("PLAYER_REGEN_ENABLED")
	local panel = _G.SettingsPanel
	if panel and ns.Flag(panel:IsShown()) then ns.OpenOptions(self.page) end
end)
-- (BlockedLineTest.lua: whether a pick waits for the fight's end, and
-- dropping it.)
function ns.SettingsPickAfterFight(cancel)
	local waiting, page = pickAfterFight:IsEventRegistered("PLAYER_REGEN_ENABLED"), pickAfterFight.page
	if cancel then pickAfterFight:UnregisterEvent("PLAYER_REGEN_ENABLED") end
	return waiting, page
end
-- Settings opened by us in a fight with Forever's gamepad UI: the left list's
-- gamepad cursor calls (SmartNavigation, SetAttribute) are blocked then, a
-- yellow "Interface action failed" line each, harmless (the cursor just isn't
-- set on those lines). Players want the settings in fights, so they open
-- anyway; the dev error box and log skip those blocks (ns.QuietSettingsBlock)
-- until the fight ends. (Opened in the fight and kept waiting till its end
-- before, ad4926f9; put back 2026-11-20.)
local fightOpened = CreateFrame("Frame")
fightOpened:SetScript("OnEvent", function(self)
	self:UnregisterEvent("PLAYER_REGEN_ENABLED")
	ns.settingsOpenedInFight = nil
end)
function ns.SettingsOpenedInFight(on)
	ns.settingsOpenedInFight = on or nil
	if on then fightOpened:RegisterEvent("PLAYER_REGEN_ENABLED") else fightOpened:UnregisterEvent("PLAYER_REGEN_ENABLED") end
end
-- Whether a blocked action (its stack) is the one above: skipped, counted.
-- Known by its stack too (our pick + the gamepad cursor's SetSecureValue), not
-- only by the flag: a flag one caller had to set missed some (2026-11-22,
-- Tools/errors/known.lua settings-pick-in-fight-gamepad). The flag still
-- covers later redraws of the list in that fight (scrolling), with no pick of
-- ours in their stack.
ns.quietSettingsBlocks = 0
function ns.QuietSettingsBlock(stack)
	if type(stack) ~= "string" or not stack:find("SmartNavigation", 1, true) then return false end
	local ours = stack:find("PickSettingsCategory", 1, true) and stack:find("SetSecureValue", 1, true)
	if not (ns.settingsOpenedInFight or ours) then return false end
	ns.quietSettingsBlocks = ns.quietSettingsBlocks + 1
	return true
end
-- (BlockedLineTest.lua: whether an open waits for the fight's end, and
-- dropping it.)
function ns.OptionsOpenAfterFight(cancel)
	local waiting = openAfterFight:IsEventRegistered("PLAYER_REGEN_ENABLED")
	if cancel then openAfterFight:UnregisterEvent("PLAYER_REGEN_ENABLED") end
	return waiting
end

-- Opens the settings, at a sub-page by name if given (else the main page).
-- In combat Settings.OpenToCategory is blocked for addons ("Interface action
-- failed because of an AddOn": its ShowUIPanel is). Where the window itself
-- isn't protected it's shown and the page picked directly; where it is
-- (retail, in a fight), it opens when the fight ends.
-- (Pages that went into others: their old names, for links and saved ones.)
local MOVED_PAGES = { ["Combat Vision"] = "Card Vision", ["Story Vision"] = "Card Vision", ["Cards"] = "Card Vision", ["Combat Style"] = "Card Vision",
	["Story Style"] = "Card Vision", ["Community"] = "New features", -- (Community: in Help & Community, 2026-12-05)
	-- (Card Vision's tabs and cards' pages: one screen since 2026-12-21, ns.CardsOldPage picks what they showed.)
	["Card Styles"] = "Card Vision", ["Card General"] = "Card Vision", ["Card Gains"] = "Card Vision",
	["Card Settings"] = "Card Vision", ["Card Style"] = "Card Vision", ["Card Sounds"] = "Card Vision",
	["Player Cast Style"] = "Unit Cast Style", -- (your cast bar: on the Cast Bars tab since 2026-12-26, ns.UnitOldPage)
	["Damage Vision Look"] = "Damage Vision", -- (one page since 2026-12-26, Visions/DamagePage.lua)
	["Range Hint Style"] = "Range Vision", -- (one page since 2026-12-25, Visions/RangePage.lua)
	["Emote Vision Settings"] = "Emote Vision", ["Emote Vision Nameplates"] = "Emote Vision",
	["Emote Vision Style"] = "Emote Vision", -- (one page since 2026-12-25, Visions/EmotePage.lua)
	["Quest Talk Style"] = "Quest Vision", ["Quest Item Style"] = "Quest Vision", -- (one page since 2026-12-25, Visions/QuestPage.lua)
	["Roll Style"] = "Roll Vision", -- (one page since 2026-12-25, Visions/RollPage.lua)
	["Style Pages"] = "Style General", ["Style Quick"] = "Style General", -- (one page since 2026-12-26, Style/StylePage.lua)
	["Letterbox Style"] = "Letterbox", ["Weather Style"] = "Weather", -- (one page each since 2026-12-26, VisualsPages.lua)
	["Wheels"] = "Master wheel", -- (Wheels: a band of Quality of Life, its hub gone, 2026-12-05)
	-- (Addons: the Interface hub's Addons band, its hub gone, 2026-12-09; its
	-- General page that band's own page, ns.AddBandPages.)
	-- (Its band one page since 2026-12-23, the Addons page: "Advanced Frames".)
	-- (Show and Show Advanced, one page each since 2026-12-26: UI/ShowPages.lua. Its line: ns.ShowOldPage.)
	["Personal Resources"] = "HUD:units", ["PRD Keep Up"] = "HUD:prd", ["Group Reveal"] = "HUD:party", ["HUD:raid"] = "HUD:party",
	["Minimap"] = "HUD:minimap", ["Quest tracker"] = "HUD:quests", ["Quest QoL"] = "HUD:quests", ["Chat"] = "HUD:chat",
	["Chat bubbles"] = "HUD:chat", ["Bubble Style"] = "HUD:chat", ["Timers"] = "HUD:combat", ["Buffs/debuffs"] = "HUD:buffs", ["Info bars"] = "HUD:interface",
	["Nameplate Names"] = "Nameplates", ["Plate Icons"] = "Nameplates",
	["Error Messages"] = "HUD:interface", ["Swing timer"] = "HUD:swingtimer",
	["Addons"] = "Advanced Frames", ["Addons General"] = "Advanced Frames" }
ns.MOVED_PAGES = MOVED_PAGES
-- A settings page's canvas by its name (RegisterSubpage's), for the test
-- commands that open and read pages (StyleSixTest.lua).
function ns.SettingsPageCanvas(name) return subpages[name] or (ns.settingsCanvases and ns.settingsCanvases[name]) end

-- Picks a settings page (category object or id), opening the window if need be.
-- Out of a fight always through the game's Settings.OpenToCategory, never our
-- own SelectCategory: picking one of our pages moves the left list from the
-- game's pages to the AddOns ones and the game makes the list again (SetCategorySet
-- > CreateCategories). Done from our SelectCategory, that list stays written by
-- us all session; Escape > Options in a fight later moves it back, reads what we
-- wrote, and every settings line's gamepad call is blocked (Forever, 1756 yellow
-- lines). Through OpenToCategory the list stays clean: /cine debug taintopen 7
-- PASS, 0 blocked (2026-11-20). (OpenToCategory may print one "Interface action
-- failed" line out of a fight now and then, the gamepad focus it sets: one line,
-- harmless.) In a fight (no gamepad UI, window not protected: ns.OpenOptions)
-- the window is shown and the page picked directly; OpenToCategory's ShowUIPanel
-- is blocked then.
function ns.PickSettingsCategory(panel, target)
	local id = target
	if type(target) == "table" then id = target.GetID and target:GetID() end
	if not InCombatLockdown() and Settings and Settings.OpenToCategory and id then
		Settings.OpenToCategory(id)
		return
	end
	if type(target) == "number" then target = panel and panel.GetCategory and panel:GetCategory(target) or nil end
	if panel and panel.SelectCategory and type(target) == "table" then
		-- (A fight: marked here, for every caller, so the gamepad UI's blocked
		-- lines stay out of the dev box: ns.QuietSettingsBlock.)
		if InCombatLockdown() or ns.testFakeFight then ns.SettingsOpenedInFight(true) end
		if not panel:IsShown() then panel:Show() end
		panel:SelectCategory(target)
	elseif panel and not InCombatLockdown() then
		ShowUIPanel(panel)
	end
end

function ns.OpenSettingsCategory(target)
	ns.PickSettingsCategory(SettingsPanel, target)
end

function ns.OpenOptions(page)
	-- (The Cinematic page asked for (/cine, the minimap button) while it holds
	-- an in-page hub (Style's pages): that hub's tab with its overview, as the
	-- path's Cinematic step. The page already current, nothing else put it
	-- away: favstars styleline, q9bac.)
	if (page == nil or page == "") and mainCanvas and mainCanvas.hubIn and ns.ShowHubTab then
		ns.ShowHubTab(mainCanvas.hubIn)
	end
	if page and ns.CardsOldPage then ns.CardsOldPage(page) end
	if page == "Style Quick" and ns.StylePageAt then ns.StylePageAt("more") end
	if page and ns.ShowOldPage then ns.ShowOldPage(page) end -- (a tab folded into its page: its line open there)
	if page and ns.UnitOldPage then ns.UnitOldPage(page) end -- (your cast bar's old tab: Cast Bars, at your bar)
	page = MOVED_PAGES[page] or page
	if page and ns.PlateOldPage then page = ns.PlateOldPage(page) end -- (Quick, Layout...: Nameplate Style, there)
	-- (Keybinds: a tab of the Cinematic page's Settings since 2026-12-05.)
	if (page == "Keybinds" or page == L["Keybinds"]) and ns.ShowKeybindsTab then
		ns.ShowKeybindsTab()
		page = nil
	end
	-- (Profiles: a tab of the Cinematic page's Settings since 2026-12-08.)
	if (page == "Profiles" or page == L["Profiles"]) and ns.ShowProfilesTab then
		ns.ShowProfilesTab()
		page = nil
	end
	-- (Favorites: a tab of the Cinematic page since 2026-12-05, no line of its own.)
	if (page == "Favorites" or page == L["Favorites"]) and ns.ShowFavoritesTab then
		ns.ShowFavoritesTab()
		page = nil
	end
	local asked = page -- (as asked, before its hub: picked again after a fight)
	-- (a UI Manager page: that page, then UI Manager open at it)
	local hubName = page and HubTab(page)
	page = hubName or page
	-- (some pages are registered by their name as shown)
	if page and not subpages[page] and subpages[L[page]] then page = L[page] end
	-- (A left-out part's page has no line: the Cinematic page at Settings >
	-- Unloaded, where it's loaded again. A favorite, a link, a search match.)
	if page and (menu.hidden[page] or (menu.PageLeftOut and menu.PageLeftOut(page))) then
		if ns.ShowUnloadedTab then ns.ShowUnloadedTab() end
		page, hubName, asked = nil, nil, nil
	end
	-- (A hub with no line (menu.inPage, Style): the Cinematic page, the hub
	-- under its tab at the page HubTab picked.)
	if page and menu.inPage[page] and ns.ShowHubInPage then
		ns.ShowHubInPage(page)
		page, hubName = nil, nil
	end
	-- (A hub's icon: opened on its own line in the left list, lit there.)
	local line = hubName and menu.lineNow[hubName]
	-- (ns.testFakeFight: BlockedLineTest.lua takes the fight path out of one.)
	if InCombatLockdown() or ns.testFakeFight then
		local panel = category and SettingsPanel
		-- (With Forever's gamepad UI too: SelectCategory redraws the left list,
		-- whose lines set the gamepad cursor's anchor with SetAttribute, blocked
		-- in a fight, "Interface action failed" once a line; harmless, and kept
		-- out of the dev error box: ns.SettingsOpenedInFight.)
		if panel and panel.SelectCategory and not panel:IsProtected() and _G.SmartNavigation then
			-- (Forever's gamepad UI: no page pick in a fight. SelectCategory of
			-- our page moves the left list to the AddOns set under our taint,
			-- and the game's own Escape > Options in a later fight then has
			-- every row blocked, 1756 lines: /cine debug fightopen step 3,
			-- 2026-11-22, Tools/errors/known.lua settings-list-tainted-escape-
			-- options. The window opens where the game leaves it; our page is
			-- picked the clean way (OpenToCategory) when the fight ends, if
			-- it's still open.)
			ns.SettingsOpenedInFight(true)
			panel:Show()
			pickAfterFight.page = asked
			pickAfterFight:RegisterEvent("PLAYER_REGEN_ENABLED")
			ns.Print(L["Cinematic's page comes up when the fight ends"])
		elseif panel and panel.SelectCategory and not panel:IsProtected() then
			panel:Show()
			ns.PickSettingsCategory(panel, line or subpages[page] or category)
		elseif not (panel and panel:IsShown()) then
			openAfterFight.page = page
			openAfterFight:RegisterEvent("PLAYER_REGEN_ENABLED")
			ns.Print(L["settings can't be opened in combat; they'll open when the fight ends"])
		end
		return
	end
	if category and Settings and Settings.OpenToCategory then
		ns.OpenSettingsCategory(line or subpages[page] or category)
	elseif InterfaceOptionsFrame_OpenToCategory then
		-- Called twice: the first call can land on the wrong page in old clients.
		InterfaceOptionsFrame_OpenToCategory(subpages[page] or mainCanvas)
		InterfaceOptionsFrame_OpenToCategory(subpages[page] or mainCanvas)
	end
end

-- A page opened at one of its rows: scrolled to it and glowing, as a search
-- match is (the Why window's links). label: the row's text, matched whole;
-- not found on the page, the page alone opens.
function ns.OpenOptionsAt(page, label, settingKey)
	local asked = page -- (an old tab's name: with no setting found, its line open: ns.ShowOldPage)
	page = ns.ShowPageOfOld and ns.ShowPageOfOld(page) or MOVED_PAGES[page] or ns.CooldownOldPage and ns.CooldownOldPage(page)
		or page
	local found
	for _, each in ipairs(searchPages) do
		if each.key == page or (page and each.key == L[page]) then found = each break end
	end
	-- (By its setting's key first: that control, on its page or any.)
	if settingKey and not InCombatLockdown() and ns.OpenSettingByKey(settingKey, found) then return end
	local wanted = SearchText(label)
	if found and wanted and not InCombatLockdown() then
		wanted = wanted:lower()
		for _, entry in ipairs((BuildSearchIndex({ found }))) do
			if entry.lower == wanted and entry.edges then
				ShowMatch(entry)
				return
			end
		end
	end
	ns.OpenOptions(asked)
end

-- A setting's own control, by its key (its id: nfHealthPlayer, and so
-- on): its page opened, scrolled to it and glowing. page: looked on first
-- (a key can have a control on more than one page). False: none found.
function ns.OpenSettingByKey(settingKey, page)
	if type(settingKey) ~= "string" or settingKey == "" then return false end
	local _, keyed = BuildSearchIndex(page and { page } or nil)
	local entry = keyed[settingKey]
	if not entry and page then
		_, keyed = BuildSearchIndex()
		entry = keyed[settingKey]
	end
	if not entry then return false end
	ShowMatch(entry)
	return entry.text, entry.page.name or "Cinematic"
end
-- (For the dev copy's /cine debug findtabs, FindTabsTest.lua: what /cine find
-- <id> goes to, its frame and page.)
function ns.FindEntryOf(settingKey)
	local _, keyed = BuildSearchIndex()
	return keyed[settingKey]
end

-- /cine debug ids: every page's controls, those with an id (/cine find <id>)
-- and those without one yet (a checkbox, slider, box or button you could
-- click, made without a setting's key or a grid row), as text to copy.
-- (Hidden ones too: a closed section's, another tab's.)
-- ns.SettingIds(): the lines for both lists ("id | page | label" and "page |
-- label"), and the settings without one (the offline check's, before a
-- release): { page, label } each for a checkbox, slider or number box that
-- isn't marked noSettingId (a control with no one setting of its own: a
-- row's, a theme's or a wheel's value, a tab's switch).
local SETTING_CONTROLS = { CheckButton = true, Slider = true, EditBox = true }
function ns.SettingIds()
	ns.MakeLazyPages("the setting ids")
	Refresh()
	local CONTROLS = { CheckButton = true, Slider = true, EditBox = true, Button = true }
	local with, without, missing, seen = {}, {}, {}, {}
	for _, page in ipairs(searchPages) do
		local pageName = page.name or "Cinematic"
		local function walk(frame)
			if frame.searchSkip then return end
			local id = ns.SettingIdOf(frame)
			if not id and frame.RowId then
				local ok, rowId = pcall(frame.RowId)
				id = ok and type(rowId) == "string" and ("row:" .. rowId) or nil
			end
			local label = SearchText(frame.searchLabel)
			-- (A page's Enable switch: its checkbox hidden, its label taken off,
			-- the switch in the page's header: named so, not left blank.)
			if frame.hiddenSwitch then label = "Enable Page (page header switch)" end
			local kind = frame:GetObjectType()
			for _, each in ipairs(frame.searchKeys or {}) do -- (TickDropdown's ticks)
				if not seen[each.key] then
					seen[each.key] = true
					with[#with + 1] = ("%s | %s | %s"):format(each.key, pageName, SearchText(each.label) or "")
				end
			end
			if id and not seen[id] then
				seen[id] = true
				with[#with + 1] = ("%s | %s | %s"):format(id, pageName, label or "")
			elseif not id and label and CONTROLS[kind] then
				without[#without + 1] = ("%s | %s"):format(pageName, label)
				if SETTING_CONTROLS[kind] and not frame.noSettingId then
					missing[#missing + 1] = { page = pageName, label = label }
				end
			end
			for _, child in ipairs({ frame:GetChildren() }) do walk(child) end
		end
		walk(page.canvas.content)
	end
	return with, without, missing
end
-- The ids /cine find reaches (its search index's keys), for the prerelease
-- check that every id ns.SettingIds lists is one: a control on a hidden tab
-- was left out, 2026-11-19.
function ns.FindableIds()
	ns.MakeLazyPages("the findable ids")
	local _, keyed = BuildSearchIndex()
	return keyed
end
function ns.SettingIdsReport()
	local with, without = ns.SettingIds()
	table.sort(with)
	local out = { ("Cinematic %s: %d ids, %d controls without one"):format(ns.Version and ns.Version() or "?",
		#with, #without), "", "== Without an id (page | label) ==" }
	for _, line in ipairs(without) do out[#out + 1] = line end
	out[#out + 1] = ""
	out[#out + 1] = "== Ids (id | page | label): /cine find <id> =="
	for _, line in ipairs(with) do out[#out + 1] = line end
	ns.ShowReportText("Setting ids", "Press Ctrl+C to copy.", table.concat(out, "\n"))
end

-- The key (Bindings.xml): opens the settings at the Cinematic page last shown,
-- or closes them. Close(true): without it the window goes back to the Game
-- Menu, and ToggleGameMenu is blocked for addons. In a fight it goes as
-- ns.OpenOptions does: hidden directly where the window isn't protected, left
-- open where it is (Escape still closes it).
function Cinematic_ToggleSettings()
	local panel = SettingsPanel or InterfaceOptionsFrame
	if not (panel and ns.Flag(panel:IsShown())) then
		ns.OpenOptions(ns.lastOptionsPage)
	elseif InCombatLockdown() then
		if not panel:IsProtected() then panel:Hide() end
	elseif panel.Close then
		panel:Close(true)
	else
		HideUIPanel(panel)
	end
end

-- Whether there's a settings page by that name on this client (a hub's
-- page or a page of its own), as ns.OpenOptions takes it.
function ns.HasOptionsPage(page)
	page = MOVED_PAGES[page] or page
	-- (A left-out part's: no line to open, the welcome window's links leave it out.)
	if menu.PageLeftOut and menu.PageLeftOut(page) then return false end
	-- (Tabs of the Cinematic page's Settings, once pages: ns.OpenOptions opens them.)
	if page == "Profiles" or page == "Keybinds" then return true end
	return (ns.IsHubPage ~= nil and ns.IsHubPage(page)) or subpages[page] ~= nil or subpages[L[page]] ~= nil
end

-- The Cinematic page the settings window shows, by name as ns.OpenOptions
-- takes it ("" for the main page), and its scroll frame if it has one; nil
-- with none shown. (DevReload.lua: reopened after a reload.)
function ns.ShownOptionsPage()
	for _, page in ipairs(searchPages) do
		-- (The Cinematic page holding a hub (menu.inPage): the hub's page shown.)
		if page.key and not (page.canvas == mainCanvas and mainCanvas.hubIn) and ns.Flag(page.canvas:IsVisible()) then
			-- (A hub's band pages share one canvas: the band it shows.)
			return page.canvas.bandShown or page.key, page.canvas.scroll
		end
	end
	if mainCanvas and ns.Flag(mainCanvas:IsVisible()) then return "", mainCanvas.scroll end
end

-- Sub-page: mouseover. Groups of frames that come up together when you
-- mouse over any of them (db.hoverGroups, Frames.lua's ns.GetHoverGroups),
-- and the events that bring each group up besides.
-- The text typed into a popup's edit box (named differently on some clients).
local function PopupText(popup)
	local box = popup.editBox or popup.EditBox or (popup.GetEditBox and popup:GetEditBox())
	return box and (box:GetText() or ""):match("^%s*(.-)%s*$") or "", box
end

-- The popup an edit box is in (on some clients it sits inside a holder frame).
local function PopupOf(box)
	local frame = box
	while frame and not frame.which do
		frame = frame:GetParent()
	end
	return frame
end

-- A popup asking for a profile name: Enter accepts, Escape cancels.
-- opts: initial(data) for the text it starts with (else data), maxLetters,
-- and width for a wider box than usual (put back after: the box is shared).
local function NamePopup(text, accept, opts)
	opts = opts or {}
	local usualWidth
	return {
		text = text, button1 = ACCEPT, button2 = CANCEL,
		hasEditBox = true, maxLetters = opts.maxLetters or 32,
		OnShow = function(self, data)
			local _, box = PopupText(self)
			if box then
				if opts.width then
					usualWidth = box:GetWidth()
					-- (No wider than the popup: the game doesn't widen it to fit,
					-- so a wider box ran out past its edges.)
					local room = (self:GetWidth() or 0) - 50
					box:SetWidth(room > usualWidth and math.min(opts.width, room) or usualWidth)
				end
				box:SetText((opts.initial and opts.initial(data)) or data or "")
				box:HighlightText()
				box:SetFocus()
			end
		end,
		OnHide = function(self)
			local _, box = PopupText(self)
			if box and usualWidth then
				box:SetWidth(usualWidth)
				usualWidth = nil
			end
		end,
		-- accept returns true to keep the popup open (a name that can't be used).
		OnAccept = function(self, data) return accept(PopupText(self), data) end,
		EditBoxOnEnterPressed = function(box)
			local popup = PopupOf(box)
			if popup and not accept(PopupText(popup), popup.data) then
				popup:Hide()
			end
		end,
		EditBoxOnEscapePressed = function(box)
			local popup = PopupOf(box)
			if popup then popup:Hide() end
		end,
		timeout = 0, whileDead = true, hideOnEscape = true,
	}
end

ns.NamePopup = NamePopup -- (Vitals Vision's themes too: LowHealth.lua)

-- Checks a new profile name (old: the one being renamed); says why not on
-- screen if it can't be used. Names differing only in capitals count as the
-- same (/cine profile ignores them).
local function NameFree(name, old)
	local taken = ns.FindProfile(name)
	local why
	if name == "" then
		why = L["A profile needs a name."]
	elseif taken and taken ~= old then
		why = L["There's already a profile called %s."]:format(ns.ProfileLabel(taken))
	end
	if why then
		UIErrorsFrame:AddMessage(why, 1, 0.1, 0.1)
		ns.Print(why)
		return false
	end
	return true
end

-- (For the General page's cameras too: CameraManager.lua.)
ns.NamePopup = NamePopup
StaticPopupDialogs.CINEMATIC_PROFILE_RENAME = NamePopup(L["Rename the profile:"], function(name, old)
	if not old or name == old then return end
	if not NameFree(name, old) then return true end
	ns.RenameProfile(old, name)
	Refresh()
end)
StaticPopupDialogs.CINEMATIC_PROFILE_NOTE = NamePopup(L["Describe the profile:"], function(text, name)
	ns.SetProfileNote(name, text)
	Refresh()
end, { initial = function(name) return ns.ProfileNote(name) or "" end, maxLetters = 200, width = 360 })
StaticPopupDialogs.CINEMATIC_PROFILE_DELETE = {
	text = L["Delete the profile %s?"],
	button1 = YES, button2 = NO,
	OnAccept = function(_, name)
		ns.DeleteProfile(name)
		Refresh()
	end,
	timeout = 0, whileDead = true, hideOnEscape = true,
}
StaticPopupDialogs.CINEMATIC_PROFILE_RESET = {
	text = L["Put the profile %s back to how it started? Every change you've made to it will be lost."],
	button1 = YES, button2 = NO,
	OnAccept = function()
		ns.ResetSettings()
		Refresh()
	end,
	timeout = 0, whileDead = true, hideOnEscape = true,
}
-- (A profile with a reset point of the player's goes back to that: Profiles.lua.)
StaticPopupDialogs.CINEMATIC_PROFILE_RESET_POINT = {
	text = L["Put the profile %s back to how you last saved it? Changes you've made since then will be lost."],
	button1 = YES, button2 = NO,
	OnAccept = function()
		ns.ResetSettings()
		Refresh()
	end,
	timeout = 0, whileDead = true, hideOnEscape = true,
}
-- (A built-in the player saved over: back to their save, or as it came. Original is the third button, not the second:
-- Escape runs the second's.)
StaticPopupDialogs.CINEMATIC_PROFILE_RESET_ORIGINAL = {
	text = L["Put the profile %s back to how you last saved it, or to the original?"],
	button1 = L["Last save"], button2 = CANCEL, button3 = L["Original"],
	OnAccept = function()
		ns.ResetSettings()
		Refresh()
	end,
	OnAlt = function()
		ns.ResetProfile(true)
		Refresh()
	end,
	timeout = 0, whileDead = true, hideOnEscape = true,
}
-- Save: the profile as it is now becomes what Reset goes back to (the one
-- it replaces kept among the backups: Profiles.lua). No question asked.
function ns.SaveProfilePoint(name)
	ns.SaveResetPoint(name)
	ns.Print(L["profile %s saved: Reset puts it back to this"]:format(ns.ProfileLabel(name)))
	Refresh()
end
-- Reset profile's question: back to the reset point, or to how it started (a built-in saved over: which of the two).
function ns.AskResetProfile()
	local name = ns.ActiveProfile()
	ns.ShowPopup(not ns.HasResetPoint() and "CINEMATIC_PROFILE_RESET" or ns.IsBuiltinProfile(name) and "CINEMATIC_PROFILE_RESET_ORIGINAL"
		or "CINEMATIC_PROFILE_RESET_POINT", ns.ProfileLabel(name))
end
-- Reset Everything on the left, Reset Settings on the right; Reset Everything
-- asks again, as nothing it deletes comes back (ns.ResetAddon).
-- (Their paragraphs read left-aligned; centred again on hide, as the game
-- reuses the popup frames for its own.)
local function PopupFontString(popup)
	return popup.text or popup.Text or (popup.GetTextFontString and popup:GetTextFontString())
end
-- (The game's own width back on hide: see WidenPopupText.)
local function AlignPopupText(popup, side)
	local text = PopupFontString(popup)
	if not (text and text.SetJustifyH) then return end
	text:SetJustifyH(side)
	if side == "CENTER" and popup.cineTextWidth then
		text:SetWidth(popup.cineTextWidth)
		popup.cineTextWidth = nil
	end
end
-- The text wider than the game's 290 (narrow in a three-button popup, 440
-- wide), and the popup's height by what that saves. After the game has
-- built and sized the popup (it sets the width back as it shows one), and
-- once more a frame later in case it lays it out again.
local function WidenPopupText(popup, which, width)
	local text = PopupFontString(popup)
	if not (popup and popup.which == which and popup:IsShown() and text and text.SetWidth) then return end
	if math.abs(text:GetWidth() - width) < 1 then return end
	local before = text:GetHeight()
	popup.cineTextWidth = popup.cineTextWidth or text:GetWidth()
	text:SetWidth(width)
	popup:SetHeight(popup:GetHeight() + text:GetHeight() - before)
end
function ns.ShowResetPopup()
	local popup = ns.ShowPopup("CINEMATIC_ADDON_RESET")
	if not popup then return end
	WidenPopupText(popup, "CINEMATIC_ADDON_RESET", 400)
	C_Timer.After(0, function() WidenPopupText(popup, "CINEMATIC_ADDON_RESET", 400) end)
end
-- The question (the text's first line) centred over the left-aligned rest:
-- a line of its own on the popup, its place in the text left blank.
local function CenterPopupTitle(popup)
	local text = PopupFontString(popup)
	local full = text and text.GetText and text:GetText()
	if type(full) ~= "string" then return end
	local title, rest = full:match("^(.-)\n\n(.*)$")
	if not title then return end
	if not popup.cineTitle then
		popup.cineTitle = popup:CreateFontString(nil, "ARTWORK")
		popup.cineTitle:SetFontObject(text:GetFontObject() or "GameFontHighlight")
		popup.cineTitle:SetJustifyH("CENTER")
	end
	popup.cineTitle:ClearAllPoints()
	popup.cineTitle:SetPoint("TOP", text, "TOP")
	popup.cineTitle:SetText(title)
	popup.cineTitle:Show()
	text:SetText("\n\n" .. rest)
end
StaticPopupDialogs.CINEMATIC_ADDON_RESET = {
	OnShow = function(self)
		AlignPopupText(self, "LEFT")
		CenterPopupTitle(self)
	end,
	OnHide = function(self)
		AlignPopupText(self, "CENTER")
		if self.cineTitle then self.cineTitle:Hide() end
	end,
	text = L["Reset Cinematic?\n\nReset Settings: every setting goes back to how it was on install, and you start on " ..
		"the default profile. Nothing you made is deleted: your own profiles, cameras, scripts, themes, rules, " ..
		"wheels and backups stay, and so do flight times and what Cinematic has learned as you played.\n\n" ..
		"Your Edit Mode layouts stay too.\n\n" ..
		"Reset EVERYTHING: deletes all of it, as on a fresh install, and Cinematic's Edit Mode layouts are " ..
		"deleted so your own comes back.\n\n" ..
		"Either way the UI reloads and the game settings Cinematic changed go back to yours."],
	button1 = L["Reset EVERYTHING"], button2 = CANCEL, button3 = L["Reset Settings"],
	-- (A frame later: shown from OnAccept, this popup is still up, so the game
	-- stacks the new one below it; once this one has gone it takes its place.)
	OnAccept = function() C_Timer.After(0, function() ns.ShowPopup("CINEMATIC_ADDON_RESET_ALL") end) end,
	OnAlt = function() ns.ResetAddon(true) end,
	cineReload = 3, -- (Reset Settings reloads; Forever: a secure Reload over it, QoL/Reload.lua)
	timeout = 0, whileDead = true, hideOnEscape = true,
}
StaticPopupDialogs.CINEMATIC_ADDON_RESET_ALL = {
	text = L["Delete everything in Cinematic? Your own profiles, cameras, scripts, themes, rules, wheels and " ..
		"backups are deleted for good, along with every setting. This can't be undone."],
	button1 = L["Reset EVERYTHING"], button2 = CANCEL,
	OnShow = function(self) AlignPopupText(self, "LEFT") end,
	OnHide = function(self) AlignPopupText(self, "CENTER") end,
	OnAccept = function() ns.ResetAddon() end,
	cineReload = 1,
	timeout = 0, whileDead = true, hideOnEscape = true, showAlert = true,
}

-- The page helpers LowHealth.lua's Vitals Vision page uses. (Out here: the
-- function below is at Lua's cap of 60 outside locals it can use.)
ns.lowHealthKit = { CreateScrollPage = CreateScrollPage, Label = Label, PageShown = PageShown,
	RegisterSubpage = RegisterSubpage, Tooltip = Tooltip, PageIntro = PageIntro, Stack = Stack,
	Check = Check, Slider = Slider, GreyUnless = GreyUnless, Refresh = Refresh, Dropdown = Dropdown,
	PageSwitch = PageSwitch, AddControl = function(control) controls[#controls + 1] = control end,
	Header = Header, CreateKeybindButton = CreateKeybindButton, RefreshKeybinds = RefreshKeybinds,
	StopListening = StopListening, FitContentHeight = FitContentHeight, SetSection = SetSection, SectionState = SectionState,
	Choice = Choice, OpenColorPicker = OpenColorPicker, BoxLine = BoxLine, RecordKey = RecordKey, ListBox = ListBox, RecordRow = RecordRow,
	-- (fn after the page's Reset page has put its settings back)
	OnReset = function(content, fn) resetHooks[content] = fn end }

-- The pages are built once the language is known (Locales.lua): first the
-- text this file made as it ran is translated again.
ns.OnLanguage(function()
	-- (How long making every page takes at login, in the log: for deciding
	-- whether pages should be made as they first open. Tools/growth-plan.md.)
	local buildStarted = type(debugprofilestop) == "function" and debugprofilestop()
	-- (Each page's own time, between laps: the slowest go in the log too.)
	local laps, lastLap = {}, buildStarted
	-- (And the Lua memory each took, garbage too: /cine debug pagecost reads it, ns.settingsPagesBuilt.)
	local kbStarted = collectgarbage("count")
	local lastKB = kbStarted
	if ns.settingsLapHook then ns.settingsLapHook(false) end -- (the build starts: Tools/offline/lazyaudit.lua)
	local function Lap(name)
		if type(lastLap) ~= "number" then return end
		local now, kb = debugprofilestop(), collectgarbage("count")
		laps[#laps + 1] = { name = name, ms = now - lastLap, kb = kb - lastKB }
		lastLap, lastKB = now, kb
		if ns.settingsLapHook then ns.settingsLapHook(name) end -- (Tools/offline/lazyaudit.lua: what each piece made)
	end
	PVP_TIP, ZOOM_TIP, INPUT_PAUSE_TIP = L[PVP_TIP], L[ZOOM_TIP], L[INPUT_PAUSE_TIP]
	ns.TranslateFields(PLACES, 2)
	ns.TranslateFields(QUEST_SIDES, "text")
	for key, tip in pairs(EVENT_TIPS) do
		EVENT_TIPS[key] = L[tip]
	end
	ns.TranslateFields(FRAME_COLUMNS, 1, 5)
	ns.TranslateFields(THIRD_PARTY_COLUMNS, 1) -- (the rest are FRAME_COLUMNS' own)
	ns.TranslateFields(KEYBINDS, "label", "tip", "section")
	for _, popup in ipairs({ "CINEMATIC_RESET_PAGE", "CINEMATIC_RESET_PART", "CINEMATIC_PROFILE_RENAME",
		"CINEMATIC_PROFILE_NOTE", "CINEMATIC_PROFILE_DELETE", "CINEMATIC_PROFILE_RESET", "CINEMATIC_PROFILE_RESET_POINT",
		"CINEMATIC_PROFILE_RESET_ORIGINAL", "CINEMATIC_ADDON_RESET", "CINEMATIC_ADDON_RESET_ALL", "CINEMATIC_RESET_SECTION" }) do
		local dialog = StaticPopupDialogs[popup]
		dialog.text = L[dialog.text]
		-- (Its own buttons' words too, made before the language was known. The
		-- game's own, like YES, are in the player's language already.)
		for _, button in ipairs({ "button1", "button2", "button3" }) do
			if type(dialog[button]) == "string" then dialog[button] = L[dialog[button]] end
		end
	end
	StaticPopupDialogs.CINEMATIC_LANGUAGE_RELOAD = {
		text = L["Cinematic's language changes after a reload. Reload now?"],
		button1 = RELOADUI or L["Reload"], button2 = L["Later"],
		OnAccept = function() ns.Reload() end, cineReload = 1,
		timeout = 0, whileDead = true, hideOnEscape = true,
	}
	if ns.distanceUnit then -- (in English only: UI/SettingsPage.lua's Distance unit)
		StaticPopupDialogs.CINEMATIC_DISTANCE_RELOAD = {
			text = "Distances change after a reload. Reload now?",
			button1 = RELOADUI or L["Reload"], button2 = L["Later"],
			OnAccept = function() ns.Reload() end, cineReload = 1,
			timeout = 0, whileDead = true, hideOnEscape = true,
		}
	end
	-- The game reads the floating-text font as you log in: a /reload keeps the
	-- one it has, logging out and back in takes the new one (/cine debug
	-- xprelog, Forever 2026-11-20; it once said a full restart was needed).
	StaticPopupDialogs.CINEMATIC_WORLD_TEXT_RESTART = {
		-- (No Exit button: Quit is the game's alone, forbidden from an addon's
		-- popup, tested on Forever 2026-11-10.)
		text = L["Floating text changes after you log out and back in (/reload isn't enough). The same goes for getting it back: until you log out it stays hidden, even with Cinematic turned off."],
		button1 = CLOSE or L["Close"],
		timeout = 0, whileDead = true, hideOnEscape = true,
	}

	Lap("(texts and popups)")
	PageMakers.CreatePanel()
	Lap("CreatePanel")
	-- Sub-pages in the order they're listed: what fades and shows, then the look
	-- and sound, then the camera modes (their shared page and events first),
	-- keybinds. (Their place in the left list: menu.order.)
	PageMakers.CreateRevealPanel()
	Lap("CreateRevealPanel")
	PageMakers.CreateCombatPanel()
	Lap("CreateCombatPanel")
	ns.CreateShowPages(ns.lowHealthKit) -- (UI/ShowPages.lua)
	Lap("CreateShowPages")
	PageMakers.CreateExtrasPanel()
	Lap("CreateExtrasPanel")
	-- (Visions/RangeHint.lua: not with Visions left out.)
	if ns.RangeHintChoices then
		if ns.CreateRangePage then ns.CreateRangePage(ns.lowHealthKit) end -- (Visions/RangePage.lua)
		Lap("CreateRangeHintPanel")
	end
	-- (Only with a Cooldown Manager: the game's, on clients that have it, or the addon.
	-- ProfileModules.lua.)
	if ns.HasCooldownManager() then
		PageMakers.CreateCooldownPanel()
		Lap("CreateCooldownPanel")
	end
	-- (The Addons hub's Links page: FrameLinks.lua.)
	ns.CreateAddonLinksPage(ns.lowHealthKit)
	Lap("CreateAddonLinksPage")
	-- (its hub listed after UI Manager's)
	if ns.ModuleLoaded("visions") then -- (Quest, Roll, Duel, Heal Vision: none with Visions left out, Modules.lua)
		PageMakers.CreateVisionPanel()
		Lap("CreateVisionPanel")
	end
	if ns.CreateVitalsVisionPanel then -- (LowHealth.lua)
		ns.CreateVitalsVisionPanel(ns.lowHealthKit)
		Lap("CreateVitalsVisionPanel")
	end
	if ns.CreateCardsPanel then -- (CardsPage.lua)
		ns.CreateCardsPanel(ns.lowHealthKit)
		Lap("CreateCardsPanel")
	end
	if ns.CreateWindGuidePanel and ns.ModuleLoaded("visions") then -- (WindGuide.lua: the dev copy only, CinematicDev.toc; a Vision)
		ns.CreateWindGuidePanel(ns.lowHealthKit)
		Lap("CreateWindGuidePanel")
	end
	if ns.CreateCraftVisionPanel and ns.ModuleLoaded("visions") then -- (CraftVision.lua: a Vision)
		ns.CreateCraftVisionPanel(ns.lowHealthKit)
		Lap("CreateCraftVisionPanel")
	end
	if ns.CreateDamageVisionPanel then -- (DamagePage.lua)
		ns.CreateDamageVisionPanel(ns.lowHealthKit)
		Lap("CreateDamageVisionPanel")
	end
	if ns.CreateQuestVisionPanel then -- (QuestPage.lua)
		ns.CreateQuestVisionPanel(ns.lowHealthKit)
		Lap("CreateQuestVisionPanel")
	end
	if ns.CreateDeathVisionPanel then -- (Tint.lua)
		ns.CreateDeathVisionPanel(ns.lowHealthKit)
		Lap("CreateDeathVisionPanel")
	end
	if ns.CreateTeleportVisionPanel then -- (TeleportVision.lua)
		ns.CreateTeleportVisionPanel(ns.lowHealthKit)
		Lap("CreateTeleportVisionPanel")
	end
	if ns.CreateEmoteVisionPanel then -- (EmotePage.lua)
		ns.CreateEmoteVisionPanel(ns.lowHealthKit)
		Lap("CreateEmoteVisionPanel")
	end
	-- (their hub, Style, listed after Visions)
	-- (Name Style, Nameplate Style's Smart: Style pages, none with it left out,
	-- Modules.lua. Name Style a Style page again 2026-12-10, the user.)
	if ns.ModuleLoaded("style") then
		if ns.CreateNamePage then ns.CreateNamePage(ns.lowHealthKit) end -- (Plates/NamePage.lua)
		Lap("CreateNamePage")
		CreateTargetArrowPanel()
		Lap("CreateTargetArrowPanel")
	end
	-- (The Atmosphere hub's Letterbox page: with Atmosphere loaded, Style or not. Modules.lua.)
	if ns.CreateLetterboxPage then -- (VisualsPages.lua)
		ns.CreateLetterboxPage(ns.lowHealthKit)
		Lap("CreateLetterboxPage")
	end
	if ns.CreateVitalsStylePanel then -- (LowHealth.lua)
		ns.CreateVitalsStylePanel(ns.lowHealthKit) -- (a Style hub page, a Vision's look: made with Style left out too, its palette the way in)
		Lap("CreateVitalsStylePanel")
	end
	if ns.CreateConflictsPanel then -- (Conflicts.lua)
		ns.CreateConflictsPanel(ns.lowHealthKit)
		Lap("CreateConflictsPanel")
	end
	if ns.CreateCombatTextStylePanel then -- (CombatTextStyle.lua)
		ns.CreateCombatTextStylePanel(ns.lowHealthKit)
		Lap("CreateCombatTextStylePanel")
	end
	if ns.CreateSelfTextStylePanel then -- (SelfTextStyle.lua)
		ns.CreateSelfTextStylePanel(ns.lowHealthKit)
		Lap("CreateSelfTextStylePanel")
	end
	if ns.CreateTooltipStylePanel then -- (TooltipPage.lua)
		ns.CreateTooltipStylePanel(ns.lowHealthKit)
		Lap("CreateTooltipStylePanel")
	end
	if ns.CreateActionBarStylePanel then -- (ActionBarStyle.lua)
		ns.CreateActionBarStylePanel(ns.lowHealthKit)
		Lap("CreateActionBarStylePanel")
	end
	if ns.CreateMinimapStylePanel then -- (MinimapStyle.lua)
		ns.CreateMinimapStylePanel(ns.lowHealthKit)
		Lap("CreateMinimapStylePanel")
	end
	if ns.CreateInterfaceRecolorPanel then -- (InterfaceRecolor.lua)
		ns.CreateInterfaceRecolorPanel(ns.lowHealthKit)
		Lap("CreateInterfaceRecolorPanel")
	end
	if ns.CreatePersonalStylePanel then -- (PersonalStyle.lua)
		ns.CreatePersonalStylePanel(ns.lowHealthKit)
		Lap("CreatePersonalStylePanel")
	end
	if ns.CreateUnitStylePanel then -- (UnitPage.lua)
		ns.CreateUnitStylePanel(ns.lowHealthKit)
		Lap("CreateUnitStylePanel")
	end
	if ns.CreateRaidStylePanel then -- (RaidStyle.lua)
		ns.CreateRaidStylePanel(ns.lowHealthKit)
		Lap("CreateRaidStylePanel")
	end
	-- (Style left out: no General page of its own, its Load button on Settings >
	-- Unloaded, where Style General asked for goes: 2026-12-06, no Style line.)
	if ns.CreateGeneralStylePanel then -- (GeneralStyle.lua)
		ns.CreateGeneralStylePanel(ns.lowHealthKit)
		Lap("CreateGeneralStylePanel")
		ns.CreateStyleThemesPanel(ns.lowHealthKit)
		Lap("CreateStyleThemesPanel")
		ns.CreateStyleOverridesPanel(ns.lowHealthKit)
		Lap("CreateStyleOverridesPanel")
	end
	ns.CreateVisionsGeneralPanel() -- (the Visions hub's General: its cards)
	Lap("CreateVisionsGeneralPanel")
	if ns.CreateVisionsStylePanel and ns.ModuleLoaded("visions") then -- (VisionsStyle.lua: every look it sets is a Vision's in Visions/)
		ns.CreateVisionsStylePanel(ns.lowHealthKit)
		Lap("CreateVisionsStylePanel")
	end
	if ns.CreateUnitCastStylePanel then -- (UnitPage.lua)
		ns.CreateUnitCastStylePanel(ns.lowHealthKit) -- (every cast bar but the nameplates': Unit Frames' Cast Bars tab)
		Lap("CreateUnitCastStylePanel")
	end
	if ns.CreatePlatePage then -- (PlatePage.lua: Nameplates > Style)
		ns.CreatePlatePage(ns.lowHealthKit)
		Lap("CreatePlatePage")
	end
	PageMakers.CreateEffectsPanel()
	Lap("CreateEffectsPanel")
	-- (The Atmosphere hub's other pages, and the Style hub's Tint page: none
	-- with Atmosphere left out, Modules.lua. Its General page has the box.)
	if ns.ModuleLoaded("atmosphere") then
		-- (The tint's Show in row is on its Time of day page, TintStyle.lua, since 2026-12-18.)
		-- (These, Graphics Boost and Audio: Atmosphere/VisualsPages.lua.)
		ns.CreateWeatherPage(ns.lowHealthKit)
		Lap("CreateWeatherPage")
		ns.CreateScreenEffectsPage(ns.lowHealthKit)
		Lap("CreateScreenEffectsPage")
		if ns.CreateTintStylePanel then -- (TintStyle.lua; an effect's look: made with Style left out too, Modules.lua)
			ns.CreateTintStylePanel(ns.lowHealthKit, "look") -- (the Color tint)
			ns.CreateTintStylePanel(ns.lowHealthKit, "time") -- (Time of day, with the tint's Show in row: page "Tint")
			ns.CreateTintStylePanel(ns.lowHealthKit, "zones")
			Lap("CreateTintStylePanel")
		end
		ns.CreateGraphicsPage(ns.lowHealthKit)
		Lap("CreateGraphicsPage")
		ns.CreateAudioPage(ns.lowHealthKit)
		Lap("CreateAudioPage")
	end
	PageMakers.CreateCamerasPanel()
	Lap("CreateCamerasPanel")
	if ns.CreateTriggersPanels then -- (TriggersPage.lua)
		ns.CreateTriggersPanels(ns.lowHealthKit)
		Lap("CreateTriggersPanels")
	end
	-- Each camera's own settings, in a section apiece.
	if ns.ModuleLoaded("cameras") then -- (a camera page: none with Cameras left out, Modules.lua)
		PageMakers.CreateCameraSettingsPanel()
		Lap("CreateCameraSettingsPanel")
	end
	if ns.CreateMyShotsPanel and not ns.SHOTS_RETIRED then -- (ShotsPage.lua; retired in the dev copy)
		ns.CreateMyShotsPanel(ns.lowHealthKit)
		Lap("CreateMyShotsPanel")
	end
	if ns.CreateShoulderCamPanel then -- (ShoulderCam.lua)
		ns.CreateShoulderCamPanel(ns.lowHealthKit)
		Lap("CreateShoulderCamPanel")
	end
	if ns.CreateSkyrideCamPanel then -- (SkyrideCam.lua: retail)
		ns.CreateSkyrideCamPanel(ns.lowHealthKit)
		Lap("CreateSkyrideCamPanel")
	end
	if ns.CreateCameraScriptsPanel then -- (CameraScriptsPage.lua)
		ns.CreateCameraScriptsPanel(ns.lowHealthKit)
		Lap("CreateCameraScriptsPanel")
	end
	if ns.CreateWheelsPanels then -- (WheelsPage.lua; its hub listed after Camera)
		ns.CreateWheelsPanels(ns.lowHealthKit)
		Lap("CreateWheelsPanels")
	end
	-- (its code is Camera.lua's: none with Cameras left out. Audit 2026-11-25. A
	-- Quality of Life page: none with that left out either, 2026-12-05.)
	if ns.ModuleLoaded("cameras") and ns.ModuleLoaded("qol") then
		PageMakers.CreateFishingPanel()
		Lap("CreateFishingPanel")
	end
	PageMakers.CreateQualityPanel()
	Lap("CreateQualityPanel")
	if ns.CreateKeyboardMapPage then -- (KeyboardMap.lua)
		ns.CreateKeyboardMapPage(ns.lowHealthKit)
		Lap("CreateKeyboardMapPage")
	end
	Lap("CreateKeybindsPanel")
	-- Help & Community's Help, Updates and Community pages (WhatsNew.lua, with the
	-- helpers it shares from here).
	if ns.CreateWhatsNewPanels then
		ns.CreateWhatsNewPanels({ CreateScrollPage = CreateScrollPage, Label = Label, PageShown = PageShown,
			RegisterSubpage = RegisterSubpage, Tooltip = Tooltip })
		Lap("CreateWhatsNewPanels")
	end
	if ns.CreateProfilerPanel then -- (ProfilerPage.lua: the Help hub)
		ns.CreateProfilerPanel(ns.lowHealthKit)
		Lap("CreateProfilerPanel")
	end
	if ns.CreateWhyPanel then -- (Why.lua: the Help hub)
		ns.CreateWhyPanel(ns.lowHealthKit)
		Lap("CreateWhyPanel")
	end
	if ns.CreateGameSettingsPage then -- (GameSettingsPage.lua: the Help hub)
		ns.CreateGameSettingsPage(ns.lowHealthKit)
		Lap("CreateGameSettingsPage")
	end
	-- The dev build's Module Editor, the Dev hub's last page (ModuleEditor.lua).
	if ns.isDev and ns.CreateModuleEditor then
		ns.CreateModuleEditor({ CreateScrollPage = CreateScrollPage, Label = Label, PageShown = PageShown,
			RegisterSubpage = RegisterSubpage, Tooltip = Tooltip, PageIntro = PageIntro, Header = Header })
		Lap("CreateModuleEditor")
	end
	if ns.isDev and ns.CreateAddonToolsPage then -- (AddonToolsPage.lua: the Dev hub)
		ns.CreateAddonToolsPage(ns.lowHealthKit)
		Lap("CreateAddonToolsPage")
	end
	if ns.isDev and ns.CreateHeldSettingsPage then -- (HeldSettingsPage.lua: the Dev hub)
		ns.CreateHeldSettingsPage(ns.lowHealthKit)
		Lap("CreateHeldSettingsPage")
	end
	if ns.isDev and ns.CreatePlateSwitchesPage then -- (PlateSwitchesPage.lua: the Dev hub)
		ns.CreatePlateSwitchesPage(ns.lowHealthKit)
		Lap("CreatePlateSwitchesPage")
	end
	if ns.isDev and ns.CreateNameSizingPage and not ns.isRetail then -- (NameSizingPage.lua: the Dev hub, Forever)
		ns.CreateNameSizingPage(ns.lowHealthKit)
		Lap("CreateNameSizingPage")
	end
	if ns.isDev and ns.CreateDemoHubPage then -- (DemoHub.lua: the Dev hub)
		ns.CreateDemoHubPage(ns.lowHealthKit)
		Lap("CreateDemoHubPage")
	end
	if ns.isDev and ns.CreateMinimapCopyPage then -- (MinimapCopy.lua: the Dev hub)
		ns.CreateMinimapCopyPage(ns.lowHealthKit)
		Lap("CreateMinimapCopyPage")
	end
	if ns.isDev and ns.CreateThemesTwoPage then -- (ThemesTwo.lua: the Dev hub)
		ns.CreateThemesTwoPage(ns.lowHealthKit)
		Lap("CreateThemesTwoPage")
	end
	if ns.CreateQuickCamsPage then -- (QuickCams.lua: the Camera hub)
		ns.CreateQuickCamsPage(ns.lowHealthKit)
		Lap("CreateQuickCamsPage")
	end
	-- (The left list is the areas alone since 2026-12-26: each one's page lists its own.)
	for _, hubName in ipairs(ns.HubNames()) do ns.AddBandPages(hubName) end
	menu.Flush() -- (the left list, in menu.order)
	menu.AutoFold()
	Lap("(the left list)")
	local buildEnded = type(buildStarted) == "number" and debugprofilestop()
	if type(buildEnded) == "number" and ns.Log then
		ns.Log("load", ("settings pages made in %d ms"):format(buildEnded - buildStarted))
		ns.settingsPagesBuilt = { ms = buildEnded - buildStarted, kb = collectgarbage("count") - kbStarted, laps = laps }
		table.sort(laps, function(a, b) return a.ms > b.ms end)
		for index = 1, math.min(12, #laps) do
			ns.Log("load", ("  %d ms  %s"):format(laps[index].ms, laps[index].name))
		end
	end
end)
