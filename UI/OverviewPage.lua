-- The Overview (the mock Tools/overview-one-page-mock.src.html, 2026-12-26) and what it shares with the areas' General
-- pages: one card, a line for each of Interface, Camera, Atmosphere and Visions, each with Off, CineMode or Always in
-- sight and a click to its own list, then Settings. A feature that works at another time than its area is named under
-- it ("Always: Roll Vision"); its own choice is on the area's list (ns.AreaList), a dropdown a row.
-- Every choice is one the settings already had (the pages' switches, Allow outside CineMode's ticks): no new saved key.
-- (Before it, 2026-12-17: every page of the four as rows, 2x2 scrolling tiles.)
-- Cost: nothing per frame. Painted as it shows, after a click and with the options' Refresh while it's visible: one
-- ns.HubCardPages walk an area. The dropdowns' one menu made at the first click.
local _, ns = ...
local L = ns.L

-- The areas, in the left list's order: the hub, its General page (whose switch turns the area off) and its picture.
-- cineOnly: Interface, whose Always would keep every part on through CineMode (the user, 2026-12-18). own: Camera's
-- General page has a tick of its own, over its cameras'; the other two's choice is what most of their features are on.
local AREAS = {
	{ hub = "UI Manager", label = "Interface", general = "HUD:hud", icon = "INV_Misc_Head_Human_01", cineOnly = true },
	{ hub = "Camera", label = "Camera", general = "Cameras", icon = "INV_Misc_Spyglass_03", own = true },
	{ hub = "Atmosphere", label = "Atmosphere", general = "Effects", icon = "INV_Misc_Gem_Variety_02" },
	{ hub = "Visions", label = "Visions", general = "Visions General", icon = "INV_Misc_Book_09" },
}
ns.OVERVIEW_AREAS = AREAS -- (the tests')
local AREA_OF = {}
for _, area in ipairs(AREAS) do AREA_OF[area.general] = area end

-- (Read as they're drawn: this file loads before the player's language does.)
local function Word(i, plain)
	return i == 1 and L["Off"] or i == 3 and L["Always"] or plain and L["On"] or L["CineMode"]
end
local function ChoiceTip(i, plain)
	return i == 1 and L["This page does nothing."] or i == 3 and L["Works while CineMode is off too."]
		or plain and L["This page works as its settings say."] or L["Works only while CineMode is on."]
end

-- When a feature works -------------------------------------------------------

-- A page's Allow outside CineMode ticks (Core.lua's OUTSIDE_CINE and OUTSIDE_EFFECT), by its English name: with them
-- its choices are Off, CineMode and Always. (In Options.lua till 2026-12-26, made with the Cinematic page's body.)
local OUTSIDE = {
	Nameplates = { "outsideCinePlates" },
	Effects = { "outsideCineVignette", "outsideCineWeather", "outsideCineTint", "outsideCineZones",
		"outsideCineTintColor", "outsideCineLetterbox", "outsideCineMusic" },
	["Visions General"] = { "outsideCineHeal", "outsideCineDamage", "outsideCineVitals", "outsideCineQuest",
		"outsideCineRoll", "outsideCineTeleport", "outsideCineDuel", "outsideCineEmote", "outsideCineCards",
		"outsideCineDeath", "outsideCineRange", "outsideCineCraft" },
	Tint = { "outsideCineTint" }, ["Tint Zones"] = { "outsideCineZones" }, ["Tint Style"] = { "outsideCineTintColor" },
	Letterbox = { "outsideCineLetterbox" }, Audio = { "outsideCineMusic" },
	Weather = { "outsideCineWeather" }, ["Screen Effects"] = { "outsideCineVignette" },
	Cameras = { "outsideCineCameras" },
	["Shoulder Cam"] = { "outsideCineShoulder" }, ["Skyriding Cam"] = { "outsideCineSkyride" },
	["Heal Vision"] = { "outsideCineHeal" }, ["Damage Vision"] = { "outsideCineDamage" },
	["Vitals Vision"] = { "outsideCineVitals" }, ["Quest Vision"] = { "outsideCineQuest" },
	["Roll Vision"] = { "outsideCineRoll" }, ["Teleport Vision"] = { "outsideCineTeleport" },
	["Duel Vision"] = { "outsideCineDuel" }, ["Emote Vision"] = { "outsideCineEmote" },
	["Card Vision"] = { "outsideCineCards" }, ["Death Vision"] = { "outsideCineDeath" },
	["Range Vision"] = { "outsideCineRange" }, ["Craft Vision"] = { "outsideCineCraft" },
}
-- (Held to CineMode while Cameras is: their Always does nothing then.)
local CAMERA_HELD = { ["Shoulder Cam"] = true, ["Skyriding Cam"] = true }

-- Whether a saved setting is on, as saved or as it starts.
local function KeyOn(key)
	local value = ns.GetDB()[key]
	if value == nil then value = ns.DEFAULTS and ns.DEFAULTS[key] end
	return value and true or false
end

-- The page's ticks (nil: no choice, just off and on).
function ns.OutsideTicksOf(name)
	if name == "Shoulder Cam" and not (ns.ShoulderCamUnlocked and ns.ShoulderCamUnlocked()) then return nil end
	return OUTSIDE[name]
end

-- Which is picked for a page's state (ns.HubCardPages'): 1 Off, 2 CineMode (or On, with no ticks), 3 Always.
function ns.OutsidePicked(state, ticks)
	if not state.on then return 1 end
	if not ticks or ticks.cineOnly then return 2 end
	for _, tick in ipairs(ticks) do
		if not KeyOn(tick) then return 2 end
	end
	return 3
end

-- Why a page can't take choice i now, or nil: held by the switch over it, on and off with another's, or a camera's
-- Always while Cameras is on CineMode.
function ns.OutsideInertLine(state, ticks, i)
	if state.held then return ns.HeldSwitchLine(state.key) end
	if state.fixed and (i == 1 or not ticks) then return L["On and off with the General page's switch."] end
	if i == 3 and ticks and CAMERA_HELD[state.name] and ns.GetDB().outsideCineCameras == false then
		return L["Cameras (Camera tab) is set to CineMode."]
	end
end

-- The writes of a pick: the page's own switch, then its ticks. Gives whether it was taken.
local function Write(name, ticks, i)
	local on = not ns.PageSwitchOff(name) -- (read again: the page may be painted from before)
	if on ~= (i > 1) then ns.FlipPageSwitch(name) end -- (its click plays the sound)
	if i > 1 and ticks then
		local db = ns.GetDB()
		for _, tick in ipairs(ticks) do db[tick] = i == 3 end
		if ns.RefreshOutsideCine then ns.RefreshOutsideCine(true) end
		if on and PlaySound and SOUNDKIT then PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) end
	end
	if ns.RefreshOptions then ns.RefreshOptions() end
end
function ns.OutsideApply(state, ticks, i)
	if not state or ns.OutsideInertLine(state, ticks, i) then return false end
	Write(state.name, ticks, i)
	return true
end

-- An area as its settings are now: its General page's state (nil: not on this client), the choice it's on, off or
-- not (what most of its features that are on work at; Camera's own tick), and the names of those on another.
local function Read(area)
	local general, cine, always = nil, {}, {}
	for _, page in ipairs(ns.HubCardPages(area.hub) or {}) do
		if page.name == area.general then
			general = page
		elseif not area.cineOnly and page.hasSwitch and not page.dev then
			local ticks = ns.OutsideTicksOf(page.name)
			-- (Held by the area's own switch: on by its own.)
			if ticks and (page.on or page.held and page.key and KeyOn(page.key)) then
				local list = KeyOn(ticks[1]) and always or cine
				list[#list + 1] = page.label
			end
		end
	end
	if not general then return nil end
	local ticks = not area.cineOnly and OUTSIDE[area.general] or nil
	local mode = 2
	if area.own then
		mode = KeyOn(ticks[1]) and 3 or 2
		if mode == 2 then always = {} end -- (held to CineMode with it)
	elseif #cine + #always > 0 then
		mode = #always > #cine and 3 or 2
	elseif ticks then -- (none on: the ticks themselves)
		mode = ns.OutsidePicked({ on = true }, ticks)
	end
	return general, mode, mode == 3 and cine or always, ticks
end

-- An area's choice (1 Off, 2 CineMode, 3 Always), by its General page's name; then the choice it's on or comes back
-- to, and the names on the other one.
function ns.AreaPicked(name)
	local general, mode, apart = Read(AREA_OF[name])
	if not general then return nil end
	return (general.held or not general.on) and 1 or mode, mode, apart
end

-- An area's choice picked: its switch, and every feature's ticks when it's another choice than it was on. Off and back
-- on, or the same one again, leaves the ones set apart as they are.
function ns.AreaPick(name, i)
	local general, mode, _, ticks = Read(AREA_OF[name])
	if not general or ns.OutsideInertLine(general, ticks, i) then return false end
	Write(name, i ~= mode and ticks or nil, i)
	return true
end

-- The demo eyes --------------------------------------------------------------

-- A page with a demo (ShowMe.lua's DEMOS key) has an eye on its row, in its icon's place while the mouse is on it: a
-- click plays it on the real screen, the Settings window faded and a Stop notice up (UI/DemoEye.lua,
-- Tools/overview-eyes-plan.md; on the Overview's rows till 2026-12-26). Only a demo this client has.
local DEMO_OF = {
	["Combat Text Style"] = "combatText", -- (Interface's others: below)
	["Shoulder Cam"] = "shoulder", ["Cameras"] = "camera", ["Camera/Cameras"] = "camera", -- (Auto Cams' band switch row, by the band's id: the welcome window's Auto Cams demo)
	["Skyriding Cam"] = "camSkyride", ["Quick Cams"] = "camQuick", ["Controls"] = "camControls",
	["Tint"] = "atmoTime", ["Tint Zones"] = "atmoZones", ["Tint Style"] = "atmoColor", ["Letterbox"] = "bars",
	["Weather"] = "atmoWeather", ["Screen Effects"] = "screenEffects", ["Audio"] = "atmoAudio",
	["Heal Vision"] = "heal", ["Damage Vision"] = "damage", ["Vitals Vision"] = "vitalsFall", ["Roll Vision"] = "roll",
	["Duel Vision"] = "duel", ["Death Vision"] = "deathVision", ["Teleport Vision"] = "tele", ["Emote Vision"] = "emote",
	["Card Vision"] = "cardMoments", ["Range Vision"] = "range", ["Quest Vision"] = "quest", ["Craft Vision"] = "craft",
}
-- Those the window goes all the way out for: Atmosphere's, drawn over the whole screen (the user 2026-12-26), and the
-- Visions', in the middle of it or where they really come up (Visions/VisionDemos.lua, Profiles/ShowMe.lua). And the
-- cameras' (Camera/CameraDemos.lua, ShowMe.lua's shoulder and camera): the whole view moves.
local HIDES = { shoulder = true, camera = true, camSkyride = true, camQuick = true, camControls = true, atmoTime = true, atmoZones = true, atmoColor = true, bars = true, atmoWeather = true, screenEffects = true,
	atmoAudio = true, range = true, quest = true, craft = true, heal = true, damage = true, vitalsFall = true, roll = true,
	duel = true, deathVision = true, tele = true, emote = true, cardMoments = true, combatText = true }
-- (Interface's rows: a story each, on your real frames or a card, UI/InterfaceDemos.lua.)
for page, key in pairs(ns.INTERFACE_DEMOS) do DEMO_OF[page], HIDES[key] = key, true end
ns.OVERVIEW_DEMOS = DEMO_OF -- (the tests')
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

-- A list row's eye (StylePages.lua's compact rows): row the row's button, icon its picture, name its page. Made with the
-- row; nothing per frame: shown and hidden as the mouse comes and goes and as a demo starts or ends.
local eyes -- (every eye made, for the demos' one listener)
function ns.RowEye(row, icon, name, size)
	local demo = DEMO_OF[name]
	if not (demo and ns.MakeDemoEye and ns.ShowMeAvailable and ns.ShowMeAvailable(demo)) then return end
	local eye = ns.MakeDemoEye(row, demo, { size = size, notice = true, hide = HIDES[demo],
		fade = function() return TopOf(row) end })
	eye:SetPoint("CENTER", icon, "CENTER")
	eye:SetFrameLevel(row:GetFrameLevel() + 2) -- (over the row's button: q712b)
	eye:Hide()
	-- (From the row onto the eye the mouse leaves neither: the row's area holds the eye's.)
	function eye.Sync()
		eye:Update()
		local show = eye.running or row:IsMouseOver() or eye:IsMouseOver()
		eye:SetShown(show and true or false)
		icon:SetShown(not show)
	end
	eye.RowEnter = function() eye:LookRound() EyeTip(eye) end
	eye.RowLeave = function()
		if GameTooltip:IsOwned(eye) then GameTooltip:Hide() end
		eye.Sync()
	end
	row:HookScript("OnEnter", function()
		eye:Show()
		icon:Hide()
		eye:Update()
		eye:LookRound()
	end)
	row:HookScript("OnLeave", eye.Sync)
	-- (The page gone, or the settings: a demo it started ends, whose window is faded.)
	row:HookScript("OnHide", function() if eye.running and ns.DemoEyeStop then ns.DemoEyeStop() end end)
	if not eyes then
		eyes = {}
		if ns.ShowMeListen then
			ns.ShowMeListen(function()
				for _, each in ipairs(eyes) do
					if each:GetParent():IsVisible() then each.Sync() end
				end
			end)
		end
	end
	eyes[#eyes + 1] = eye
	return eye
end

-- The dropdown ---------------------------------------------------------------

-- Off, CineMode or Always on a list's row (Off or On for a page with no such choice), rounded: the switches' pill art cut
-- in three (both ends a half disc, the middle stretched), its color the pick's: gray, green, blue.
local DROP_W, DROP_H = 96, 22
local DROP_LOOK = { -- (edge, fill, text) by pick: Off and CineMode the pill switch's own colors
	{ { 0.35, 0.35, 0.37 }, { 0.07, 0.07, 0.08 }, { 0.62, 0.62, 0.64 } },
	{ { 0.42, 0.78, 0.48 }, { 0.23, 0.56, 0.29 }, { 0.92, 0.97, 0.92 } },
	{ { 0.5, 0.74, 0.95 }, { 0.2, 0.42, 0.68 }, { 0.93, 0.96, 1 } },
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

-- The one menu, for every dropdown: made at the first click, shown under the one clicked, shut by a pick, a click
-- anywhere else or its page going.
local menu
local ITEM_H = 24
local function CloseMenu()
	if menu then
		menu:Hide()
		menu.catch:Hide()
	end
end
local function MakeMenu()
	local C = ns.CardColors()
	menu = CreateFrame("Frame", nil, UIParent)
	menu:SetFrameStrata("FULLSCREEN_DIALOG")
	menu:EnableMouse(true)
	menu:Hide()
	ns.CardBox(menu, C.GROUND, C.HOVER_EDGE, 8)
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
		item:SetSize(DROP_W, ITEM_H)
		item.index = i
		local hover = item:CreateTexture(nil, "HIGHLIGHT")
		hover:SetAllPoints()
		hover:SetColorTexture(1, 1, 1, 0.08)
		item.label = item:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		item.label:SetPoint("LEFT", item, "LEFT", 10, 0)
		item:SetScript("OnClick", function(self)
			local drop = menu.drop
			CloseMenu()
			if not drop then return end
			if drop.area then ns.AreaPick(drop.area, self.index) else ns.OutsideApply(drop.state, drop.ticks, self.index) end
		end)
		item:SetScript("OnEnter", function(self)
			local drop = menu.drop
			if not drop then return end
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(self.label:GetText() or "", 1, 0.82, 0)
			GameTooltip:AddLine(ChoiceTip(self.index, not drop.ticks), 1, 1, 1, true)
			local why = ns.OutsideInertLine(drop.state, drop.ticks, self.index)
			if why then GameTooltip:AddLine(why, 1, 0.25, 0.25, true) end
			GameTooltip:Show()
		end)
		item:SetScript("OnLeave", function() GameTooltip:Hide() end)
		menu.items[i] = item
	end
	menu:SetScript("OnHide", function() GameTooltip:Hide() end)
	ns.choiceMenu = menu -- (the tests')
end
local function OpenMenu(drop)
	if menu and menu:IsShown() and menu.drop == drop then return CloseMenu() end
	if not drop.state then return end
	if not menu then MakeMenu() end
	menu.drop = drop
	local last = drop.ticks and not drop.ticks.cineOnly and 3 or 2
	local pick = drop.pick
	for i, item in ipairs(menu.items) do
		item:SetShown(i <= last)
		item:ClearAllPoints()
		item:SetPoint("TOP", menu, "TOP", 0, -4 - (i - 1) * ITEM_H)
		item.label:SetText(Word(i, not drop.ticks))
		if i == pick then item.label:SetTextColor(1, 0.82, 0) else item.label:SetTextColor(0.9, 0.9, 0.9) end
		item:SetAlpha(ns.OutsideInertLine(drop.state, drop.ticks, i) and 0.4 or 1)
	end
	menu:SetSize(DROP_W + 8, last * ITEM_H + 8)
	menu:SetScale(drop:GetEffectiveScale() / UIParent:GetEffectiveScale())
	menu:ClearAllPoints()
	menu:SetPoint("TOPRIGHT", drop, "BOTTOMRIGHT", 0, -2)
	menu.catch:Show()
	menu:Show()
end

-- The dropdown itself: Look(state, ticks, pick) paints it. (area: an area's General page, its pick ns.AreaPick's.)
local CINE_ONLY = { cineOnly = true } -- (Interface's: Off or CineMode)
local function MakeDrop(parent, area)
	local drop = CreateFrame("Button", nil, parent)
	drop:SetSize(DROP_W, DROP_H)
	drop.area = area
	drop.searchSkip = true
	drop.edge = PillLayer(drop, "BACKGROUND", "Pill", 0)
	drop.fill = PillLayer(drop, "BORDER", "Track", 0)
	local glow = PillLayer(drop, "HIGHLIGHT", "Track", 0)
	glow.Color(1, 1, 1, 0.1)
	drop.label = drop:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	drop.label:SetPoint("LEFT", drop, "LEFT", 11, 0)
	drop.caret = drop:CreateTexture(nil, "OVERLAY")
	drop.caret:SetTexture("Interface\\Buttons\\Arrow-Down-Up")
	drop.caret:SetDesaturated(true) -- (the art is gold: gray it, so the pick's color is the one shown)
	drop.caret:SetSize(11, 11)
	drop.caret:SetPoint("RIGHT", drop, "RIGHT", -8, -1)
	drop:SetScript("OnClick", function(self)
		if not (self.state and self.state.held) then OpenMenu(self) end
	end)
	drop:SetScript("OnEnter", function(self)
		local why = self.state and self.state.held and ns.HeldSwitchLine(self.state.key)
		if not why then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(why, 1, 1, 1, 1, true)
		GameTooltip:Show()
	end)
	drop:SetScript("OnLeave", function() GameTooltip:Hide() end)
	drop:SetScript("OnHide", function(self) if menu and menu.drop == self then CloseMenu() end end)
	function drop.Look(state, ticks, pick)
		drop.state, drop.ticks, drop.pick = state, ticks, pick
		local look = DROP_LOOK[pick]
		drop.edge.Color(look[1][1], look[1][2], look[1][3])
		drop.fill.Color(look[2][1], look[2][2], look[2][3])
		drop.label:SetText(Word(pick, not ticks))
		drop.label:SetTextColor(look[3][1], look[3][2], look[3][3])
		drop.caret:SetVertexColor(look[3][1], look[3][2], look[3][3])
		drop:SetAlpha(state.held and 0.4 or 1)
	end
	return drop
end

-- A row's (ns.MakeCardList's opts.control): Paint(state) as the list is painted.
local function RowChoice(card, entry)
	if entry.state == nil then return nil end -- (a page with no switch)
	local drop = MakeDrop(card)
	drop:SetPoint("RIGHT", card, "RIGHT", -12, 0)
	function drop.Paint(state)
		if not state then return end
		local ticks = ns.OutsideTicksOf(state.name)
		-- (Held by the area's switch: what it comes back to, dim.)
		local on = state.on or state.held and state.key and KeyOn(state.key)
		local pick = on and ns.OutsidePicked({ on = true }, ticks) or 1
		drop.Look(state, ticks, pick)
		local dim = pick == 1 or state.held
		card.picture:SetDesaturated(dim)
		card.picture:SetAlpha(dim and 0.6 or 1)
		card.name:SetAlpha(dim and 0.6 or 1)
	end
	return drop
end

-- An area's list on its own page: a row a page, no headings. Atmosphere's and Visions' have a dropdown each; Interface's
-- (two columns, the fight's and nameplates down the left) and Camera's (its Auto Cams one row) are on or off only, so a switch.
-- (Atmosphere's Time of day, Zones and Color tint are equal rows, each its own choice: the user, 2026-12-26.)
local LIST_OPTS = { compact = true, roomy = true, flat = true, control = RowChoice }
local SWITCH_OPTS = { ["UI Manager"] = { compact = true, roomy = true, flat = true, columns = 2,
		secondColumn = "HUD:chat" },
	Camera = { compact = true, roomy = true, flat = true, bands = true } }
function ns.AreaList(kit, content, hub, own)
	local list = ns.HubCards(content, hub, own, 600, SWITCH_OPTS[hub] or LIST_OPTS)
	if not list then return end
	list.Refresh()
	-- (Painted with the options' Refresh while it shows: a pick here, or a switch flipped elsewhere.)
	local control = CreateFrame("Frame", nil, list)
	control:SetSize(1, 1)
	control.searchSkip = true
	control.Refresh = function() if list:IsVisible() then list.Refresh() end end
	kit.AddControl(control)
	return list
end

-- An area's choice by its General page's title, in the page's switch's place (Options.lua's MakeHeaderSwitch, whose
-- switch goes hidden): name, that page's. A dropdown as its rows': the path has no room for three side by side.
function ns.AreaChoice(kit, toggle, name)
	local drop = MakeDrop(toggle:GetParent(), name)
	drop:SetFrameLevel(toggle:GetFrameLevel())
	drop:SetPoint("LEFT", toggle, "LEFT", 4, 0)
	toggle:Hide()
	drop.Refresh = function()
		if not (drop:IsVisible() and ns.GetDB()) then return end
		local area = AREA_OF[name]
		local general, mode, _, ticks = Read(area)
		if area.cineOnly then ticks = CINE_ONLY end
		if general then drop.Look(general, ticks, (general.held or not general.on) and 1 or mode) end
	end
	drop:SetScript("OnShow", drop.Refresh)
	kit.AddControl(drop)
	drop.Refresh()
	return drop
end

-- Off, CineMode, Always, side by side ----------------------------------------

local SEG_W, SEG_H = 78, 26
local SEG_FILL = { { 0.23, 0.23, 0.245 }, { 0.23, 0.56, 0.29 }, { 0.2, 0.42, 0.68 } }
local CLEAR = { 0, 0, 0, 0 }
-- count: 2 (Off, CineMode) or 3. The one picked lit in its color. Paint(pick, why): why, the line it can't change for.
local function MakeSegments(parent, count, onPick)
	local C = ns.CardColors()
	local box = CreateFrame("Frame", nil, parent)
	box.searchSkip = true
	ns.CardBox(box, C.GROUND, C.HOVER_EDGE, 7)
	box.buttons = {}
	local width = SEG_W
	for i = 1, count do
		local button = CreateFrame("Button", nil, box)
		local lit = CreateFrame("Frame", nil, button)
		lit:SetAllPoints()
		lit:SetFrameLevel(button:GetFrameLevel())
		ns.CardBox(lit, SEG_FILL[i], CLEAR, 6)
		lit:Hide()
		local words = CreateFrame("Frame", nil, button) -- (over the lit ground)
		words:SetAllPoints()
		words:SetFrameLevel(button:GetFrameLevel() + 2)
		button.lit = lit
		button.label = words:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		button.label:SetPoint("CENTER")
		button.label:SetText(Word(i))
		width = math.max(width, math.ceil(button.label:GetStringWidth()) + 18)
		button:SetScript("OnClick", function()
			if not box.why then onPick(i) end
		end)
		button:SetScript("OnEnter", function(self)
			if box.pick ~= i and not box.why then self.label:SetTextColor(1, 1, 1) end
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(Word(i), 1, 0.82, 0)
			GameTooltip:AddLine(ChoiceTip(i), 1, 1, 1, true)
			if box.why then GameTooltip:AddLine(box.why, 1, 0.25, 0.25, true) end
			GameTooltip:Show()
		end)
		button:SetScript("OnLeave", function() box.PaintWords() GameTooltip:Hide() end)
		box.buttons[i] = button
	end
	for i, button in ipairs(box.buttons) do
		button:SetSize(width, SEG_H - 2)
		button:SetPoint("LEFT", box, "LEFT", 1 + (i - 1) * width, 0)
	end
	box:SetSize(count * width + 2, SEG_H)
	function box.PaintWords()
		for i, button in ipairs(box.buttons) do
			local tone = i == box.pick and 1 or 0.6
			button.label:SetTextColor(tone, tone, tone)
		end
	end
	function box.Paint(pick, why)
		box.why = why
		box:SetAlpha(why and 0.4 or 1)
		if box.pick == pick then return end
		box.pick = pick
		for i, button in ipairs(box.buttons) do button.lit:SetShown(i == pick) end
		box.PaintWords()
	end
	return box
end

-- The page -------------------------------------------------------------------

local CARD_W, LINE_H, PAD = 600, 58, 4
local BLUE = { 0.56, 0.77, 0.95 }

-- "Always: Roll Vision", two names at most, then "+ 3"; all: every name.
local function ApartLine(mode, names, all)
	if #names == 0 then return "" end
	local text = #names > 2 and not all and names[1] .. ", " .. names[2] .. " + " .. (#names - 2) or table.concat(names, ", ")
	return Word(5 - mode) .. ": " .. text
end

-- Made into the Cinematic page's Overview the first time it shows (Options.lua's FillOverview). Gives the frame, with
-- Refresh(); overviewRows: the tests'.
function ns.MakeOverviewInto(parent, kit)
	local content = CreateFrame("Frame", nil, parent)
	content:SetWidth(math.max(300, parent:GetWidth() or 0))
	content.searchSkip = true -- (the settings' own pages are what search finds)
	local C = ns.CardColors()
	local card = CreateFrame("Frame", nil, content)
	card:SetPoint("TOPLEFT")
	ns.CardBox(card, C.RAISED, C.EDGE, 10)
	local rows = {}
	local Refresh -- (below)

	local function Line(label, icon, onClick)
		local row = CreateFrame("Button", nil, card)
		row:SetHeight(LINE_H)
		row.over = row:CreateTexture(nil, "HIGHLIGHT")
		row.over:SetAllPoints()
		row.over:SetColorTexture(1, 1, 1, 0.04)
		row.hair = row:CreateTexture(nil, "ARTWORK")
		row.hair:SetHeight(1)
		row.hair:SetPoint("TOPLEFT", 8, 0)
		row.hair:SetPoint("TOPRIGHT", -8, 0)
		row.hair:SetColorTexture(1, 1, 1, 0.07)
		row.icon = row:CreateTexture(nil, "ARTWORK")
		row.icon:SetSize(30, 30)
		row.icon:SetPoint("LEFT", 8, 0)
		row.icon:SetTexture("Interface\\Icons\\" .. icon)
		row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		row.chev = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		row.chev:SetPoint("RIGHT", -14, 0)
		row.chev:SetText(">")
		row.name = row:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
		row.name:SetText(label)
		row.name:SetPoint("LEFT", row.icon, "RIGHT", 14, 0)
		row:SetScript("OnClick", onClick)
		row:SetScript("OnEnter", function(self)
			self.name:SetTextColor(1, 1, 1)
			if self.apart and self.apart:IsShown() and (self.short or self.apart:IsTruncated()) then
				GameTooltip:SetOwner(self, "ANCHOR_TOP")
				GameTooltip:SetText(ApartLine(self.mode, self.names, true), 1, 1, 1, 1, true)
				GameTooltip:Show()
			end
		end)
		row:SetScript("OnLeave", function(self)
			if self.off then self.name:SetTextColor(0.565, 0.565, 0.585) else self.name:SetTextColor(1, 0.82, 0) end
			GameTooltip:Hide()
		end)
		rows[#rows + 1] = row
		return row
	end

	for _, area in ipairs(AREAS) do
		if not ns.HubLeftOut(area.hub) and ns.HubCardPages(area.hub) then
			local row = Line(L[area.label], area.icon, function() ns.OpenOptions(area.hub) end)
			row.area = area
			row.seg = MakeSegments(row, area.cineOnly and 2 or 3, function(i)
				ns.AreaPick(area.general, i)
				Refresh()
			end)
			row.seg:SetPoint("RIGHT", row, "RIGHT", -38, 0)
			row.apart = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
			row.apart:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -3)
			row.apart:SetPoint("RIGHT", row.seg, "LEFT", -10, 0)
			row.apart:SetJustifyH("LEFT")
			row.apart:SetWordWrap(false)
			row.apart:SetTextColor(BLUE[1], BLUE[2], BLUE[3])
		end
	end
	-- (Style: a page of its own under Visions, no Off, CineMode or Always: it dresses whatever shows.)
	if ns.ModuleLoaded("style") then Line(L["Style"], "INV_Misc_Gem_Variety_01", function() ns.OpenOptions("Style General") end) end
	Line(L["Settings"], "INV_Misc_Gear_08", function() ns.OpenCineModeSettings() end)
	-- (Only for who has one: Favorites had a tab here till 2026-12-26.)
	local favorites = Line(L["Favorites"], "INV_Misc_Note_01", function() ns.ShowFavoritesTab() end)
	if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("auctionhouse-icon-favorite") then
		favorites.icon:SetTexCoord(0, 1, 0, 1)
		favorites.icon:SetAtlas("auctionhouse-icon-favorite")
	end

	local function Layout()
		local width = math.min(CARD_W, math.max(300, content:GetWidth() or CARD_W))
		local y = PAD
		for _, row in ipairs(rows) do
			if row:IsShown() then
				row:SetWidth(width - 2 * PAD)
				row:ClearAllPoints()
				row:SetPoint("TOPLEFT", card, "TOPLEFT", PAD, -y)
				row.hair:SetShown(y > PAD)
				y = y + LINE_H
			end
		end
		card:SetSize(width, y + PAD)
		content:SetHeight(y + PAD)
	end

	function Refresh()
		if not ns.GetDB() then return end
		for _, row in ipairs(rows) do
			if row.area then
				local general, mode, names = Read(row.area)
				row.seg:SetShown(general ~= nil and general.hasSwitch)
				if general then
					local pick = (general.held or not general.on) and 1 or mode
					row.seg.Paint(pick, general.held and ns.HeldSwitchLine(general.key) or nil)
					row.off, row.mode, row.names, row.short = pick == 1, mode, names, #names > 2
					local line = pick > 1 and ApartLine(mode, names) or ""
					row.apart:SetText(line)
					row.apart:SetShown(line ~= "")
					row.name:ClearAllPoints()
					row.name:SetPoint("LEFT", row.icon, "RIGHT", 14, line ~= "" and 8 or 0)
					row.icon:SetDesaturated(row.off)
					row.icon:SetAlpha(row.off and 0.6 or 1)
					if row.off then row.name:SetTextColor(0.565, 0.565, 0.585) else row.name:SetTextColor(1, 0.82, 0) end
				end
			end
		end
		local has = ns.HasFavorites and ns.HasFavorites() and true or false
		if favorites:IsShown() ~= has then
			favorites:SetShown(has)
			Layout()
		end
	end

	content.overviewRows, content.overviewPaint, content.overviewFavorites = rows, Refresh, favorites -- (the tests')
	content:HookScript("OnSizeChanged", Layout)
	Layout()
	Refresh()
	-- (The options' Refresh while the page shows: a switch flipped elsewhere.)
	local control = CreateFrame("Frame", nil, content)
	control:SetSize(1, 1)
	control.searchSkip = true
	control.Refresh = function() if content:IsVisible() then Refresh() end end
	kit.AddControl(control)
	content.Refresh = function()
		Refresh()
		Layout()
	end
	return content
end
