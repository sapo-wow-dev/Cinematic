-- Cinematic: the Camera hub's General page as a camera manager. Every camera
-- (each built-in script, then yours) as an icon; a click opens a folder tab of
-- its own beside General with its script and the Scenes rows that play it,
-- each a link to its place on the Scripts or Scenes page. The General tab
-- again closes the camera's tab. (Built from Options.lua's CreateCamerasPanel.)
local _, ns = ...
local _, _, C_Timer = ns.TimedFile("Camera/CameraManager.lua")
ns.Module("cameras", function() -- (the rest of this file: only with Cameras loaded, Modules.lua)
local L = ns.L

local WIDTH = 568
-- (Rows, not square tiles, 2026-12-18, the user: "more in line with our other menu": the
-- compact card list's look, as the Cinematic page's: flat 24 high rows, an 18 icon, the name,
-- the 32x16 switch at the right, two columns, a gold heading with a line over each group.
-- The sizes are MakeCardList's (Style/StylePages.lua), kept here: its list is made once, and
-- cameras come and go.)
local TILE_W, TILE_H, TILE_GAP, COL_GAP, PER_ROW = 277, 24, 2, 14, 2
local HEAD_H, HEAD_GAP, GROUP_GAP, ICON = 20, 6, 16, 18
local SWITCH_W, SWITCH_H = 32, 16
local LINK_H = 40
local NONE_COLOR = { 0.85, 0.35, 0.28 }
local PLAIN_COLOR = { 0.6, 0.6, 0.6 }
local OFF_COLOR = { 0.45, 0.45, 0.45 }

-- Each built-in camera's icon (by script id); yours have one you pick, or
-- the spyglass.
local ICONS = {
	afk = "Interface\\Icons\\Spell_Nature_Sleep",
	cozy = "Interface\\Icons\\Spell_Fire_Fire", vista = "Interface\\Icons\\Ability_EyeOfTheOwl",
	fish = "Interface\\Icons\\Trade_Fishing", tele = "Interface\\Icons\\INV_Misc_Rune_01",
	flight = "Interface\\Icons\\Ability_Mount_Wyvern_01", flyby = "Interface\\Icons\\Ability_Hunter_EagleEye",
	walk = "Interface\\Icons\\INV_Boots_01", run = "Interface\\Icons\\Ability_Rogue_Sprint",
	death = "Interface\\Icons\\Ability_Rogue_FeignDeath", quest = "Interface\\Icons\\INV_Misc_Note_01",
	chat = 132305, -- (a file ID: the blue face in flames, picked in game)
}
local MINE_ICON = "Interface\\Icons\\INV_Misc_Spyglass_02"
local SCRIPT_ICON = "Interface\\Icons\\INV_Scroll_05"
local function IconOf(script) return script.icon or ICONS[script.id] or MINE_ICON end
ns.CameraIcon = IconOf -- (the minimap button's Cameras in use)

-- A row's camera value and the script that is it (CameraRows.lua's values:
-- a built-in camera's, true for the Die row's, "script:<id>" for a script).
local VALUE_SCRIPT = { cozy = "cozy", vista = "vista", fish = "fish", afk = "afk", tele = "tele", flight = "flight",
	quest = "quest", walk = "walk", run = "run", [true] = "death", death = "death", chat = "chat" }
-- Scripts that run inside another camera's, not cameras of their own: a
-- flight's fly-bys. Off the grid; on their camera's tab under its script.
local INSIDE = { flight = "flyby" }
local INNER = {}
for _, id in pairs(INSIDE) do INNER[id] = true end
-- (And the Skyriding Cam page's own: it plays it, made from that page, so it
-- isn't a camera to pick for a scene. Its settings are all on that page.)
INNER.skyride = true

-- Every Scenes row that plays each script: uses[id] = { { row } ... }.
local function Uses()
	local uses = {}
	local function Add(id, row)
		uses[id] = uses[id] or {}
		table.insert(uses[id], { row = row })
	end
	for _, row in ipairs(ns.CameraRowOrder()) do
		local trigger = ns.CameraRowTrigger(row)
		local value = ns.CameraRowValue(row, "camera")
		if trigger and value ~= trigger.off then
			if ns.ShotBase then value = ns.ShotBase(value) end
			local id = ns.IsScriptCamera(value) and value:sub(8) or VALUE_SCRIPT[value]
			if id then Add(id, row) end
		end
	end
	return uses
end

-- How many scenes play a camera, in words, and the color for it: with them
-- all ticked off, that says so.
local function ScenesLine(uses, none)
	local on = 0
	for _, use in ipairs(uses) do
		if ns.CameraRowOn(use.row) then on = on + 1 end
	end
	if #uses == 0 then return none, NONE_COLOR end
	if on == 0 then return #uses == 1 and L["Scene off"] or L["%d scenes off"]:format(#uses), OFF_COLOR end
	return #uses == 1 and L["1 scene"] or L["%d scenes"]:format(#uses), PLAIN_COLOR
end

-- Whether a camera plays at all, not how (2026-12-06, the user: the scenes
-- and triggers on the page confused players): on with a scene of it on, off
-- with all its scenes off.
local function AnyOn(uses)
	for _, use in ipairs(uses) do
		if ns.CameraRowOn(use.row) then return true end
	end
	return false
end
-- A camera's switch on its tile (2026-12-12, the user: "a control on this page
-- to turn cams off easily"). Off: every scene that plays it ticked off, each
-- keeping its camera, the ones that were on kept (db.groupKept["camera:<id>"],
-- as ns.FlipPageSwitch's). On: just those back, or all of them with none kept
-- that still plays it. (Each through ns.EditScene: a group's members follow.)
local function KeptKey(id) return "camera:" .. id end
local function FlipCamera(id)
	local uses = Uses()[id]
	if not uses then return end
	local db = ns.GetDB()
	db.groupKept = db.groupKept or {}
	local key = KeptKey(id)
	local turnOn, kept = not AnyOn(uses), db.groupKept[key]
	local keep, any = {}, false
	if turnOn and kept then
		for _, use in ipairs(uses) do any = any or kept[use.row] == true end
	end
	for _, use in ipairs(uses) do
		local row = use.row
		local on = ns.CameraRowOn(row)
		if on then keep[row] = true end
		local want = turnOn and (not any or kept[row] == true)
		if on ~= want then ns.EditScene(row, function() ns.SetCameraRowOn(row, want) end) end
	end
	db.groupKept[key] = not turnOn and keep or nil
end
-- Why no camera's switch can be used now (the Camera page's switch off, or the
-- Scenes page's: no scene plays a camera then), or nil.
local function HeldWhy()
	if ns.MasterOff("cameraScenes") then return ns.HeldSwitchLine("cameraScenes") end
	if ns.GetDB().cameraScenes == false then return L["Off with the Scenes page's switch."] end
end

local function Paint(text, color)
	text:SetTextColor(color[1], color[2], color[3])
	text:SetVertexColor(color[1], color[2], color[3]) -- (one on Forever)
end

-- A camera's icon on the grid: its icon, name, and its switch (TileSwitch) or a line.
local function Tile(parent, kit, onClick)
	local tile = CreateFrame("Button", nil, parent)
	tile:SetSize(TILE_W, TILE_H)
	local hover = tile:CreateTexture(nil, "HIGHLIGHT")
	hover:SetAllPoints()
	hover:SetColorTexture(1, 1, 1, 0.05)
	tile.icon = tile:CreateTexture(nil, "ARTWORK")
	tile.icon:SetSize(ICON, ICON)
	tile.icon:SetPoint("LEFT", 2, 0)
	tile.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	tile.name = kit.Label(tile, "GameFontHighlight", "")
	tile.name:SetPoint("LEFT", tile.icon, "RIGHT", 6, 0)
	tile.name:SetPoint("RIGHT", tile, "RIGHT", -(SWITCH_W + 16), 0)
	tile.name:SetJustifyH("LEFT")
	tile.name:SetWordWrap(false)
	-- (The words in the switch's place: "Not used", a camera no scene plays.)
	tile.count = kit.Label(tile, "GameFontDisableSmall", "")
	tile.count:SetPoint("RIGHT", -4, 0)
	tile:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	tile:SetScript("OnClick", function(self, button) onClick(self, button) end)
	tile:SetScript("OnLeave", function(self)
		self.name:SetTextColor(1, 1, 1)
		GameTooltip:Hide()
	end)
	tile:SetScript("OnEnter", function(self)
		self.name:SetTextColor(1, 0.82, 0)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(self.name:GetText() or "", 1, 0.82, 0)
		-- (A Special Cam's tile: its page's first line and where a click goes.)
		if self.page then
			if self.tip ~= "" then GameTooltip:AddLine(self.tip, 1, 1, 1, true) end
			GameTooltip:AddLine(L["Click to open its page."], 0.8, 0.8, 0.8, true)
			GameTooltip:Show()
			return
		end
		if self.script and self.script.desc then GameTooltip:AddLine(self.script.desc, 1, 1, 1, true) end
		GameTooltip:AddLine(self.script and L["Click to see its script and the scenes that play it."]
			or L["A new camera of yours, with a few steps to start from."], 0.8, 0.8, 0.8, true)
		if self.script and MenuUtil and MenuUtil.CreateContextMenu then
			GameTooltip:AddLine(L["Right-click to copy it, or to rename, describe, change the icon of or delete one of yours."],
				0.6, 0.6, 0.6, true)
		end
		GameTooltip:Show()
	end)
	return tile
end

-- A tile's switch, under its name in place of its line: on, or held off (why
-- says by what). flip: what a click does. (Made the first time a tile needs
-- one; on nil: none, a line or nothing there instead.)
local function TileSwitch(tile, on, why, flip)
	local switch = tile.switch
	if on == nil then
		if switch then switch:Hide() end
		return
	end
	if not switch then
		switch = CreateFrame("Button", nil, tile)
		tile.switch = switch
		ns.MakeSwitchLook(switch, SWITCH_W, SWITCH_H)
		switch:SetPoint("RIGHT", tile, "RIGHT", -4, 0)
		switch:SetHitRectInsets(-6, -4, -4, -4) -- (easier to hit than it looks)
		switch:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		switch:SetScript("OnClick", function(self, button)
			-- (A right click: the tile's menu, as anywhere else on it.)
			if button == "RightButton" then return tile:GetScript("OnClick")(tile, button) end
			if self.why then return end
			local was = self.on
			self.flip(tile)
			if PlaySound and SOUNDKIT and not tile.page then -- (a page's switch plays its own)
				PlaySound(was and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
			end
			if GameTooltip:IsOwned(self) then self:GetScript("OnEnter")(self) end
		end)
		switch:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(tile.name:GetText() or "", 1, 0.82, 0)
			GameTooltip:AddLine(self.why or self.on and L["On. Click to turn it off."] or L["Off. Click to turn it on."],
				1, 1, 1, true)
			GameTooltip:Show()
		end)
		switch:SetScript("OnLeave", function() GameTooltip:Hide() end)
	end
	switch.why, switch.flip = why, flip
	ns.PaintSwitchLook(switch, on and not why, why ~= nil)
	switch:Show()
end

-- A line on the camera's tab that opens something: an icon, a name, a line
-- under it, and where it goes on the right.
local function LinkRow(parent, kit)
	local row = CreateFrame("Button", nil, parent)
	row:SetSize(WIDTH, LINK_H)
	local bg = row:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(1, 1, 1, 0.04)
	local hover = row:CreateTexture(nil, "HIGHLIGHT")
	hover:SetAllPoints()
	hover:SetColorTexture(1, 0.82, 0, 0.1)
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(28, 28)
	row.icon:SetPoint("LEFT", 6, 0)
	row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	row.go = kit.Label(row, "GameFontNormalSmall", "")
	row.go:SetPoint("RIGHT", -10, 0)
	row.title = kit.Label(row, "GameFontHighlight", "")
	row.title:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 8, 0)
	row.title:SetPoint("RIGHT", row.go, "LEFT", -10, 0)
	row.title:SetJustifyH("LEFT")
	row.title:SetWordWrap(false)
	row.sub = kit.Label(row, "GameFontDisableSmall", "")
	row.sub:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 8, 0)
	row.sub:SetPoint("RIGHT", row.go, "LEFT", -10, 0)
	row.sub:SetJustifyH("LEFT")
	row.sub:SetWordWrap(false)
	return row
end

-- canvas, content: the General page's; title, intro, switch: what's on it
-- now (hidden off the General tab); helper: the Special Cams' cards, over
-- the cameras on General.
-- (2026-12-06, the user: players saw scripts, scenes and triggers first and
-- got confused; General is the cameras that play by themselves, then the
-- Special Cams. 2026-12-18, the user: the Advanced tab, with the Scenes,
-- Triggers and Scripts cards, goes: Auto Cams' lines in the left list open
-- those pages.)
-- Tabs: 1 General, 2 the open camera's.
local GENERAL, CAMERA = 1, 2
local active -- (the camera page last used, for the popups made once: see `me` in ns.CameraManager)

-- A page's gold group headings (a line after the text, a tip on hover): Head(n, text,
-- tip) is the n-th, made as needed and reused (cameras come and go); groupHeads: all.
local function HeadPool(grid, kit)
	local groupHeads = {}
	local function Head(n, text, tip)
		local head = groupHeads[n]
		if not head then
			head = CreateFrame("Frame", nil, grid)
			head:SetSize(WIDTH, HEAD_H)
			head.text = kit.Label(head, "GameFontNormal", "")
			head.text:SetPoint("LEFT")
			local line = head:CreateTexture(nil, "ARTWORK")
			line:SetHeight(1)
			line:SetPoint("LEFT", head.text, "RIGHT", 8, 0)
			line:SetPoint("RIGHT")
			line:SetColorTexture(1, 0.82, 0, 0.25)
			head:EnableMouse(true)
			head:SetScript("OnEnter", function(self)
				if not self.tip then return end
				GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT")
				GameTooltip:SetText(self.text:GetText() or "", 1, 0.82, 0)
				GameTooltip:AddLine(self.tip, 1, 1, 1, true)
				GameTooltip:Show()
			end)
			head:SetScript("OnLeave", function() GameTooltip:Hide() end)
			groupHeads[n] = head
		end
		head.text:SetText(text)
		head.tip = tip
		return head
	end
	return Head, groupHeads
end
-- The panel behind a grid's rows, as a compact list's: the Unit frames panel's fill and
-- edge, a few pixels past the rows. Five textures, made once; it follows the grid's size.
local function PanelBack(grid)
	local bg = grid:CreateTexture(nil, "BACKGROUND")
	bg:SetPoint("TOPLEFT", grid, "TOPLEFT", -8, 6)
	bg:SetPoint("BOTTOMRIGHT", grid, "BOTTOMRIGHT", 8, -6)
	bg:SetColorTexture(0.12, 0.12, 0.13, 0.9)
	local function Line(a, b, w, h)
		local line = grid:CreateTexture(nil, "BORDER")
		line:SetColorTexture(0.42, 0.42, 0.42, 1)
		line:SetPoint(a, bg, a)
		line:SetPoint(b, bg, b)
		if w then line:SetWidth(w) end
		if h then line:SetHeight(h) end
	end
	Line("TOPLEFT", "BOTTOMLEFT", 1)
	Line("TOPRIGHT", "BOTTOMRIGHT", 1)
	Line("TOPLEFT", "TOPRIGHT", nil, 1)
	Line("BOTTOMLEFT", "BOTTOMRIGHT", nil, 1)
end

-- The Camera hub's General page (2026-12-18, the user: "auto cams rows were removed from this
-- page", the full rows): the Special Cams, the Automatic cameras and Your cams as rows, the
-- page's switch twinned on its tab. The same rows as Auto Cams' page (ns.CameraManager draws
-- both); Scenes, Triggers and Scripts stay Auto Cams' cards.
-- Cost: nothing per frame; the rows made at the page's first need, repainted with its Refresh.
function ns.SpecialCamsPage(kit, canvas, content, title, intro, switch)
	return ns.CameraManager(kit, canvas, content, title, intro, switch, nil, nil, nil, true)
end

-- Camera > Auto Cams (the band page's place, Options.lua's ns.MakeAutoCamsPage): every
-- camera that plays by itself, Your cams, then the band's Scenes, Triggers and Scripts as
-- cards under them. tabLabel: the first folder tab's name. withSpecials: General's, the Special
-- Cams' rows first and no cards under (ns.SpecialCamsPage).
function ns.CameraManager(kit, canvas, content, title, intro, switch, helper, tabLabel, tabFlip, withSpecials)
	local openId -- (the camera whose tab is open, or nil)
	local Pick, Menu, Cards, me -- (below)

	-- The folder tabs: General and the camera's (hidden while none
	-- is open). (General holds every camera: its right-click is the page's own
	-- switch, Enable Cameras, as a tab closing everything in it, 2026-11-17.)
	local flip = switch and type(switch.settingKey) == "string" and switch.settingKey or nil
	-- (The page's header switch is that same key, and shows beside the tab's own: the user
	-- 2026-12-18, "camera missing enable toggle", both. Hidden 2026-12-16 till then.)
	content.headerSwitchTwin = flip
	-- (Auto Cams' tab: Enable Cameras, tabFlip, the page switch made at login (the Scenes one
	-- is a lazy page's: not there to flip till it's built). Every tab can be flipped: the
	-- sweep's rule.)
	local panel, tabs, ShowTab, base = ns.FolderTabs(content, { { tabLabel or L["General"], flip = flip or tabFlip },
		{ "" } },
		function(i) Pick(i) end)
	base:SetPoint("TOPLEFT", content, "TOPLEFT", 8, -(ns.FOLDER_TAB_HEIGHT + 16))
	panel:SetPoint("TOPLEFT", base)
	panel:SetPoint("RIGHT", content, "RIGHT", -8, 0)
	panel:SetHeight(1)
	tabs[CAMERA]:Hide()
	ShowTab(GENERAL)
	title:ClearAllPoints()
	title:SetPoint("TOPLEFT", panel, "BOTTOMLEFT", 8, -14)

	-- The General tab: the Special Cams' cards first under the tabs (the
	-- user, 2026-12-06), then every camera that plays by itself (built in,
	-- then yours, then + New camera).
	local grid = CreateFrame("Frame", nil, content)
	grid:SetSize(WIDTH, 1)
	if helper then
		helper:ClearAllPoints()
		helper:SetPoint("TOPLEFT", panel, "BOTTOMLEFT", 8, -14)
		grid:SetPoint("TOPLEFT", helper, "BOTTOMLEFT", 0, -18)
	else
		grid:SetPoint("TOPLEFT", panel, "BOTTOMLEFT", 8, -14)
	end
	-- (The Special Cams first, as tiles like the cameras' (2026-12-10, the
	-- user: "make shoulder cam an icon like the auto cam section"), in place
	-- of the hub's cards: a click opens the page.)
	-- (2026-12-18: rows under gold headings, as the Cinematic page's list: Special Cams,
	-- Automatic cameras, then Your cams last, the user's pick, with + New camera at its end.
	-- Headings and rows are pooled, made as needed and reused: cameras come and go.)
	local tiles, specialTiles, tailTiles = {}, {}, {}
	local Head, groupHeads = HeadPool(grid, kit) -- (groupHeads: the group headings)
	PanelBack(grid)
	-- A camera's tab.
	local view = CreateFrame("Frame", nil, content)
	view:SetSize(WIDTH, 1)
	view:SetPoint("TOPLEFT", panel, "BOTTOMLEFT", 8, -14)
	view:Hide()
	-- (Its icon: a click opens the same menu as right-clicking its tile.)
	local iconButton = CreateFrame("Button", nil, view)
	iconButton:SetSize(44, 44)
	iconButton:SetPoint("TOPLEFT")
	iconButton:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	local bigIcon = iconButton:CreateTexture(nil, "ARTWORK")
	bigIcon:SetAllPoints()
	bigIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	local iconHover = iconButton:CreateTexture(nil, "HIGHLIGHT")
	iconHover:SetAllPoints()
	iconHover:SetColorTexture(1, 1, 1, 0.15)
	iconButton:SetScript("OnClick", function(self)
		local script = openId and ns.FindCameraScript(openId)
		if script then Menu(self, script) end
	end)
	kit.Tooltip(iconButton, L["Copy this camera, or rename, describe, change the icon of or delete it if it's yours."]) -- (Rename and Delete also have buttons below.)
	local camName = kit.Label(view, "GameFontNormalLarge", "")
	camName:SetPoint("TOPLEFT", bigIcon, "TOPRIGHT", 10, -4)
	local camKind = kit.Label(view, "GameFontDisableSmall", "")
	camKind:SetPoint("TOPLEFT", camName, "BOTTOMLEFT", 0, -6)
	local camDesc = kit.Label(view, "GameFontHighlightSmall", "")
	camDesc:SetPoint("TOPLEFT", bigIcon, "BOTTOMLEFT", 0, -10)
	camDesc:SetWidth(WIDTH)
	camDesc:SetJustifyH("LEFT")
	local scriptHead = kit.Label(view, "GameFontNormal", L["Script"])
	local scriptRow = LinkRow(view, kit)
	scriptRow:SetPoint("TOPLEFT", scriptHead, "BOTTOMLEFT", 0, -6)
	scriptRow.icon:SetTexture(SCRIPT_ICON)
	scriptRow.go:SetText(L["Open on Scripts >"])
	scriptRow:SetScript("OnClick", function()
		if openId and ns.ShowCameraScript then ns.ShowCameraScript(openId) end
	end)
	-- (The script played inside it, if any: its own row, under the script's.)
	local innerRow = LinkRow(view, kit)
	innerRow:SetPoint("TOPLEFT", scriptRow, "BOTTOMLEFT", 24, -4)
	innerRow:SetWidth(WIDTH - 24)
	innerRow.icon:SetTexture(SCRIPT_ICON)
	innerRow.go:SetText(L["Open on Scripts >"])
	innerRow:SetScript("OnClick", function()
		if openId and INSIDE[openId] and ns.ShowCameraScript then ns.ShowCameraScript(INSIDE[openId]) end
	end)
	local scenesHead = kit.Label(view, "GameFontNormal", L["Played by"])
	local noScenes = kit.Label(view, "GameFontDisable", L["No scene plays this camera yet: pick it as a scene's camera on the Scenes page."])
	noScenes:SetPoint("TOPLEFT", scenesHead, "BOTTOMLEFT", 0, -8)
	noScenes:SetWidth(WIDTH)
	noScenes:SetJustifyH("LEFT")
	local sceneRows = {}
	local run = ns.PanelButton(view)
	run:SetSize(70, 22)
	run:SetText(L["Run"])
	kit.Tooltip(run, L["Runs the camera through this script now; click again to stop."])
	local function Running()
		local state = ns.CameraScriptState and ns.CameraScriptState()
		return state and state.script.id == openId
	end
	run:SetScript("OnClick", function()
		if Running() then
			ns.StopCameraScript()
		else
			local played, why = ns.PlayCameraScript(ns.FindCameraScript(openId))
			if not played then ns.Print(why) end
		end
	end)
	local runningWas
	ns.SetOnUpdate(run, function(self)
		local running = Running() and true or false
		if running ~= runningWas then
			runningWas = running
			self:SetText(running and L["Stop"] or L["Run"])
		end
	end)
	local copy = ns.PanelButton(view)
	copy:SetSize(110, 22)
	copy:SetText(L["Copy to yours"])
	copy:SetPoint("LEFT", run, "RIGHT", 6, 0)
	kit.Tooltip(copy, L["Makes a copy of this camera's script for you to change, and opens its tab."])
	-- Yours only, in Copy's place (a camera is ours or yours): the same popups as
	-- the right-click menu.
	local rename = ns.PanelButton(view)
	rename:SetSize(70, 22)
	rename:SetText(L["Rename"])
	rename:SetPoint("LEFT", run, "RIGHT", 6, 0)
	rename:SetScript("OnClick", function()
		active = me
		if openId then ns.ShowPopup("CINEMATIC_CAMERA_RENAME", nil, nil, openId) end
	end)
	kit.Tooltip(rename, L["Changes this camera's name."])
	local delete = ns.PanelButton(view)
	delete:SetSize(70, 22)
	delete:SetText(L["Delete"])
	delete:SetPoint("LEFT", rename, "RIGHT", 6, 0)
	delete:SetScript("OnClick", function()
		local script = openId and ns.MyCameraScript(openId)
		active = me
		if script then ns.ShowPopup("CINEMATIC_CAMERA_DELETE", script.name, nil, openId) end
	end)
	kit.Tooltip(delete, L["Deletes this camera. Scenes set to it go back to no camera."])

	local function Fit()
		C_Timer.After(0, function() kit.FitContentHeight(content) end)
	end

	-- (The page's Refresh after, the grid one of its controls; a page's switch runs its own.)
	local function FlipSpecial(tile) ns.FlipPageSwitch(tile.page) end
	-- (A Controls tab's own switch, its right-click on the Controls page: flipped, its hooks run.)
	local function FlipControl(tile)
		local db, key = ns.GetDB(), tile.key
		local value = db[key]
		if value == nil then value = ns.DEFAULTS[key] end
		db[key] = not value
		for prefix, fn in pairs(ns.tabSwitchHooks) do
			if key:sub(1, #prefix) == prefix then fn(db[key]) end
		end
		-- (The hooks are made with the Shoulder Cam and Controls pages' bodies: before either was
		-- opened, the setting applies from here. B127.)
		if not ns.tabSwitchHooks[key] and ns.ControlSwitchChanged then ns.ControlSwitchChanged(key) end
		if ns.RefreshOptions then ns.RefreshOptions() end
		kit.Refresh()
	end
	local function FlipTile(tile)
		FlipCamera(tile.script.id)
		kit.Refresh()
	end
	-- The first tab's rows, as the scripts are now.
	local function LayoutGrid()
		local scripts, uses, why = ns.CameraScripts(), Uses(), HeldWhy()
		local builtin, mine = {}, {}
		for _, script in ipairs(scripts) do
			if not INNER[script.id] then table.insert(script.builtin and builtin or mine, script) end
		end
		local function Slot(tile, n, top)
			tile:ClearAllPoints()
			tile:SetPoint("TOPLEFT", grid, "TOPLEFT", ((n - 1) % PER_ROW) * (TILE_W + COL_GAP),
				-(top + math.floor((n - 1) / PER_ROW) * (TILE_H + TILE_GAP)))
			tile:Show()
		end
		local function Rows(count) return math.ceil(count / PER_ROW) * (TILE_H + TILE_GAP) - TILE_GAP end
		local y, head = 0, 0
		local function Heading(text, tip)
			head = head + 1
			local h = Head(head, text, tip)
			h:ClearAllPoints()
			h:SetPoint("TOPLEFT", grid, "TOPLEFT", 0, -y)
			h:Show()
			y = y + HEAD_H + HEAD_GAP
		end
		-- (The Special Cams' rows, General's only: one walk of the Camera hub's pages.)
		local specials = 0
		if withSpecials then
			for _, page in ipairs(ns.HubCardPages and ns.HubCardPages("Camera") or {}) do
				if page.section == "Special Cams" and not page.dev then
					specials = specials + 1
					if specials == 1 then Heading(L["Special Cams"]) end
					-- (A left click opens its page; a right click, the cameras' menu on their
					-- rows, does nothing here: audit 2026-12-10.)
					local tile = specialTiles[specials] or Tile(grid, kit, function(self, button)
						if button == "LeftButton" and self.page then ns.OpenOptions(self.page) end
					end)
					specialTiles[specials] = tile
					tile.page = page.name
					local line = page.intro or ""
					tile.tip = line:match("^(.-[%.%!%?])%s") or line
					tile.icon:SetTexture(page.icon)
					tile.icon:SetDesaturated(false)
					tile.name:SetText(page.label)
					tile.count:SetText("")
					local on
					if page.hasSwitch then on = page.on and true or false end
					TileSwitch(tile, on, page.held and ns.HeldSwitchLine(page.key) or nil, FlipSpecial)
					Slot(tile, specials, y)
				end
			end
		end
		for i = specials + 1, #specialTiles do specialTiles[i]:Hide() end
		if specials > 0 then y = y + Rows(specials) + GROUP_GAP end
		-- (Built in, then yours last, + New camera at its end: the lists are each walked once.)
		local used = 0
		local function Group(list, withNew)
			local count = #list + (withNew and 1 or 0)
			for i = 1, count do
				used = used + 1
				local tile = tiles[used] or Tile(grid, kit, function(self, button)
					if button == "RightButton" then
						if self.script then Menu(self, self.script) end
					else
						Pick(CAMERA, self.script and self.script.id)
					end
				end)
				tiles[used] = tile
				local script = list[i]
				tile.script = script
				if script then
					-- (In no scene: nothing to turn on, so no switch, the words.)
					local plays = uses[script.id]
					local on
					if plays then on = AnyOn(plays) end
					TileSwitch(tile, on, why, FlipTile)
					tile.icon:SetTexture(IconOf(script))
					tile.icon:SetDesaturated(false)
					tile.name:SetText(script.name)
					tile.count:SetText(plays and "" or L["Not used"])
					Paint(tile.count, NONE_COLOR)
				else
					TileSwitch(tile)
					tile.icon:SetTexture("Interface\\PaperDollInfoFrame\\Character-Plus")
					tile.name:SetText(L["+ New camera"])
					tile.count:SetText("")
				end
				Slot(tile, i, y)
			end
			y = y + Rows(count)
		end
		Heading(L["Automatic cameras"], L["Each plays by itself when its moment comes. Click one to change it."])
		Group(builtin)
		y = y + GROUP_GAP
		Heading(L["Your cams"], L["Cameras you made or copied. Right-click a camera to copy it, or to rename, describe, change the icon of or delete one of yours."])
		Group(mine, true)
		-- (The rest of the Camera folder, General's only, in the left list's order: Quick Cams' band,
		-- then Controls' (2026-12-22, the user: General lists the folder). A row is a thing with its
		-- own switch: Quick Cams' page switch, and Controls' four tabs' switches. Cost: a few reads a
		-- paint, the rows pooled.)
		local tails = 0
		if withSpecials then
			local function TailRow(slot, page, icon, label, on, why, flip, open)
				tails = tails + 1
				local tile = tailTiles[tails] or Tile(grid, kit, function(self, button)
					if button == "LeftButton" and self.open then self.open() end
				end)
				tailTiles[tails] = tile
				tile.page, tile.tip, tile.open = page, "", open
				tile.icon:SetTexture(icon)
				tile.icon:SetDesaturated(false)
				tile.name:SetText(label)
				tile.count:SetText("")
				TileSwitch(tile, on, why, flip)
				Slot(tile, slot, y)
				return tile
			end
			local quick
			for _, page in ipairs(ns.HubCardPages and ns.HubCardPages("Camera") or {}) do
				if page.name == "Quick Cams" and not page.dev then quick = page end
			end
			if quick then
				y = y + GROUP_GAP
				Heading(L["Quick Cams"])
				local tile = TailRow(1, quick.name, quick.icon, quick.label, quick.hasSwitch and (quick.on and true or false) or nil,
					quick.held and ns.HeldSwitchLine(quick.key) or nil, FlipSpecial, function() ns.OpenOptions("Quick Cams") end)
				tile.tip = (quick.intro or ""):match("^(.-[%.%!%?])%s") or quick.intro or ""
				y = y + Rows(1)
			end
			y = y + GROUP_GAP
			Heading(L["Controls"])
			local db = ns.GetDB()
			local pageOff = db.cameraControls == false or ns.MasterOff("cameraControls")
			local why = pageOff and (db.cameraControls == false and L["Off with the Controls page's switch."]
				or ns.HeldSwitchLine("cameraControls")) or nil
			for i, control in ipairs({
				{ L["Turning"], ns.TURNING_TAB_KEY, 1, "Interface\\Icons\\Ability_Hunter_Pathfinding" },
				{ L["Head Sway"], ns.HEAD_SWAY_TAB_KEY, 2, "Interface\\Icons\\Spell_Nature_Earthquake" },
				{ L["Mouse Look"], ns.MOUSE_LOOK_TAB_KEY, 3, "Interface\\Icons\\INV_Misc_Eye_01" },
				{ L["Wheel Zoom"], ns.WHEEL_ZOOM_TAB_KEY, 4, "Interface\\Icons\\INV_Misc_Spyglass_01" },
				{ L["Follow Turns"], ns.FOLLOW_TURNS_TAB_KEY, 5, "Interface\\Icons\\Ability_Hunter_Pathfinding" } }) do
				local key = control[2]
				if key then
					local value = db[key]
					if value == nil then value = ns.DEFAULTS[key] end
					local tile = TailRow(i, "Controls", control[4], control[1], value ~= false and value ~= nil,
						why, FlipControl, function()
							ns.OpenOptions("Controls")
							C_Timer.After(0, function()
								if ns.controlsPage and ns.controlsPage.Pick then ns.controlsPage.Pick(control[3]) end
							end)
						end)
					tile.key = key
				end
			end
			y = y + Rows(5)
		end
		for i = tails + 1, #tailTiles do tailTiles[i]:Hide() end
		for i = used + 1, #tiles do tiles[i]:Hide() end
		for i = head + 1, #groupHeads do groupHeads[i]:Hide() end
		-- (To its last row's end, no gap past it: with a gap the page ran a few pixels
		-- past the window, a scroll bar for nothing, qf031's shots.)
		grid:SetHeight(y)
	end

	-- The open camera's tab: its script and the rows that play it.
	local function LayoutView()
		local script = ns.FindCameraScript(openId)
		if not script then return false end
		local uses = Uses()[openId] or {}
		bigIcon:SetTexture(IconOf(script))
		camName:SetText(script.name)
		local kind = script.builtin and L["Built-in camera"] or L["Your camera"]
		camKind:SetText(kind .. " · " .. (ScenesLine(uses, L["in no scene"])))
		camDesc:SetText(script.desc or "")
		camDesc:SetShown(script.desc ~= nil)
		scriptHead:ClearAllPoints()
		scriptHead:SetPoint("TOPLEFT", script.desc and camDesc or bigIcon, "BOTTOMLEFT", 0, script.desc and -14 or -18)
		scriptRow.title:SetText(script.name)
		scriptRow.sub:SetText(ns.CameraScriptSummary and ns.CameraScriptSummary(script) or "")
		scriptRow:SetShown(ns.ShowCameraScript ~= nil)
		local inner = INSIDE[openId] and ns.FindCameraScript(INSIDE[openId])
		innerRow:SetShown(inner and ns.ShowCameraScript ~= nil or false)
		if inner then
			innerRow.title:SetText(L["Inside it: %s"]:format(inner.name))
			innerRow.sub:SetText(ns.CameraScriptSummary and ns.CameraScriptSummary(inner) or "")
		end
		scenesHead:ClearAllPoints()
		scenesHead:SetPoint("TOPLEFT", scriptRow, "BOTTOMLEFT", 0, (inner and -(LINK_H + 4) or 0) - 18)
		local last = scenesHead
		for i, use in ipairs(uses) do
			local row = sceneRows[i] or LinkRow(view, kit)
			sceneRows[i] = row
			local trigger = ns.CameraRowTrigger(use.row)
			local name = ns.SceneRowLabel and ns.SceneRowLabel(use.row) or trigger.key
			if not ns.CameraRowOn(use.row) then name = name .. " " .. L["(off)"] end
			local sub = ns.SceneRowTriggers and ns.SceneRowTriggers(use.row) or ""
			row.title:SetText(name)
			row.sub:SetText(sub)
			row.go:SetText(L["Open on Scenes >"])
			local value = ns.CameraRowValue(use.row, "camera")
			if ns.ShotBase then value = ns.ShotBase(value) end
			local id = ns.IsScriptCamera(value) and value:sub(8) or VALUE_SCRIPT[value]
			local of = id and ns.FindCameraScript(id)
			row.icon:SetTexture(of and IconOf(of) or MINE_ICON)
			row:SetScript("OnClick", function()
				if ns.ShowSceneRow then ns.ShowSceneRow(use.row) end
			end)
			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, i == 1 and -6 or -4)
			row:Show()
			last = row
		end
		for i = #uses + 1, #sceneRows do sceneRows[i]:Hide() end
		noScenes:SetShown(#uses == 0)
		if #uses == 0 then last = noScenes end
		run:ClearAllPoints()
		run:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -18)
		copy:SetShown(script.builtin and true or false)
		rename:SetShown(not script.builtin)
		delete:SetShown(not script.builtin)
		local tab = tabs[CAMERA]
		tab:SetText(("|T%s:16:16:0:0:64:64:5:59:5:59|t %s"):format(IconOf(script), script.name))
		tab:SetWidth(math.max(48, math.ceil(tab:GetFontString():GetStringWidth()) + 18))
		return true
	end

	-- Right-clicking a camera: Open and Copy for any; Rename, Description,
	-- Change icon and Delete for yours. (Ours: Copy it to change it.)
	local function Changed()
		ns.CameraScriptChanged()
		grid.Refresh()
	end
	-- (General and Auto Cams each build this manager, but the popups below are made once: they act on
	-- the page last used, `active`, set as a tab is picked, a menu or a button opens a popup.)
	me = { Changed = Changed, Deleted = function(id)
		if openId == id then Pick(GENERAL) else grid.Refresh() end
	end }
	-- A copy of a camera, yours, with its picture, its tab opened.
	local function CopyCamera(script)
		local copied = script and ns.AddCameraScript(script)
		if not copied then
			ns.Print(L["You have 30 camera scripts already: delete one to add another."])
			return
		end
		copied.icon = copied.icon or ICONS[script.id]
		Pick(CAMERA, copied.id)
	end
	local picker = ns.IconBrowser(canvas, function(id, file) -- (every icon the game has: IconBrowser.lua)
		local mine = ns.MyCameraScript(id)
		if mine then
			mine.icon = file
			Changed()
		end
	end)
	if ns.NamePopup and not StaticPopupDialogs.CINEMATIC_CAMERA_RENAME then
		StaticPopupDialogs.CINEMATIC_CAMERA_RENAME = ns.NamePopup(L["Rename the camera:"], function(text, id)
			local mine = ns.MyCameraScript(id)
			text = text and text:gsub("|", ""):match("^%s*(.-)%s*$")
			if not mine or not text or text == "" then return end
			mine.name = text
			if active then active.Changed() end
		end, { initial = function(id) local mine = ns.MyCameraScript(id) return mine and mine.name or "" end,
			maxLetters = 40 })
		StaticPopupDialogs.CINEMATIC_CAMERA_DESC = ns.NamePopup(L["Describe the camera:"], function(text, id)
			local mine = ns.MyCameraScript(id)
			if not mine then return end
			text = text and text:gsub("|", ""):match("^%s*(.-)%s*$")
			mine.desc = text ~= "" and text or nil
			if active then active.Changed() end
		end, { initial = function(id) local mine = ns.MyCameraScript(id) return mine and mine.desc or "" end,
			maxLetters = 200, width = 360 })
		StaticPopupDialogs.CINEMATIC_CAMERA_DELETE = {
			text = L["Delete the camera %s? Scenes set to it go back to no camera."],
			button1 = YES, button2 = NO,
			OnAccept = function(_, id)
				local state = ns.CameraScriptState and ns.CameraScriptState()
				if state and state.script.id == id then ns.StopCameraScript() end
				ns.DeleteCameraScript(id)
				local kept = ns.GetDB().groupKept
				if kept then kept[KeptKey(id)] = nil end
				if active then active.Deleted(id) end
			end,
			timeout = 0, whileDead = true, hideOnEscape = true,
		}
	end
	function Menu(owner, script)
		if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
		local mine = ns.MyCameraScript(script.id) and true or false
		active = me
		ns.ContextMenu(owner, function(_, root)
			ns.MenuTitle(root, script.name)
			root:CreateButton(L["Open"], function() Pick(CAMERA, script.id) end)
			root:CreateButton(L["Copy"], function() CopyCamera(script) end)
			if mine then
				root:CreateButton(L["Rename"], function()
					ns.ShowPopup("CINEMATIC_CAMERA_RENAME", nil, nil, script.id)
				end)
				root:CreateButton(L["Description"], function()
					ns.ShowPopup("CINEMATIC_CAMERA_DESC", nil, nil, script.id)
				end)
				root:CreateButton(L["Change icon"], function() picker:Open(owner, script.id, IconOf(script)) end)
				ns.MenuDivider(root)
				root:CreateButton("|cffff4040" .. L["Delete"] .. "|r", function()
					ns.ShowPopup("CINEMATIC_CAMERA_DELETE", script.name, nil, script.id)
				end)
			end
		end)
	end

	-- The band's other pages (Scenes, Triggers, Scripts) as cards under the cameras, made
	-- the first time the first tab shows, and painted again as it shows (their dots). Off
	-- with the camera's own tab open. Cost: one walk of the Camera hub's pages a paint.
	local cards -- (nil: not made; false: none to show)
	function Cards(show)
		if withSpecials then return end -- (General: the Special Cams' rows, no cards)
		if cards == nil and show then
			cards = ns.HubCards and ns.HubCards(content, "Camera", nil, WIDTH, { only = "Cameras", here = "Camera/Cameras",
				compact = true, title = L["Scenes, triggers and scripts"], key = "Camera/Cameras" }) or false
			if cards then
				cards:SetPoint("TOPLEFT", grid, "BOTTOMLEFT", 0, -22)
				cards.searchSkip = true -- (its cards' names are their pages' own matches)
			end
		end
		if cards then
			cards:SetShown(show)
			if show then cards.Refresh() end
		end
	end

	local heads, kept, onGeneral = { title, intro, switch }, {}, true
	canvas.cameraHeads = heads -- (for the checks: Tools/offline/hubcards.lua, FavStarsTest's cameratabs)
	-- General (the camera's tab closes); CAMERA: id's (a new
	-- camera of yours for none), or the one open.
	function Pick(i, id)
		active = me
		if i == CAMERA and id == nil and openId == nil then
			local script = ns.AddCameraScript(nil, L["My camera %d"]:format(#ns.CameraScripts() + 1))
			if not script then
				ns.Print(L["You have 30 camera scripts already: delete one to add another."])
				return
			end
			id = script.id
		end
		if i == CAMERA then openId = id or openId end
		if i == CAMERA and not LayoutView() then i, openId = GENERAL, nil end
		if i ~= CAMERA then openId = nil end
		tabs[CAMERA]:SetShown(openId ~= nil)
		ShowTab(i)
		local general = i == GENERAL
		-- (The title, intro and switch hidden off General, back as General
		-- left them: the switch is hidden for good (the header's is the one
		-- shown, RegisterPageSwitch); shown again, its "Enable Cameras" sat over
		-- the tabs, qbcbf's shot 2026-12-06.)
		if onGeneral and not general then
			for _, frame in ipairs(heads) do
				kept[frame] = frame:IsShown()
				frame:Hide()
			end
		elseif general and not onGeneral then
			for _, frame in ipairs(heads) do frame:SetShown(kept[frame] or false) end
		end
		onGeneral = general
		-- (The page's header switch sits by the title, hidden off General: left shown it
		-- lay over a camera's name, the user's shot 2026-12-23. Back with General.)
		if content.pageSwitch then content.pageSwitch:SetShown(general) end
		if canvas.autoSwitch then canvas.autoSwitch:SetShown(general) end -- (Auto Cams' own, made by its title)
		if helper then helper:SetShown(general) end
		grid:SetShown(general)
		view:SetShown(i == CAMERA)
		if general then LayoutGrid() end
		Cards(general)
		if canvas.scroll then canvas.scroll:SetVerticalScroll(0) end
		Fit()
	end
	copy:SetScript("OnClick", function() CopyCamera(ns.FindCameraScript(openId)) end)

	-- Kept up with the page's Refresh (a script added or renamed, a row's
	-- camera changed), the tab that's showing.
	grid.Refresh = function()
		if not content:IsVisible() then return end
		if openId then
			if not LayoutView() then Pick(GENERAL) end
		elseif grid:IsShown() then
			LayoutGrid()
			Cards(true)
		end
		Fit()
	end
	canvas.PickCameraTab = Pick -- (for the checks: FavStarsTest's hubcards, Tools/offline/hubcards.lua)
	canvas.specialTiles, canvas.cameraGrid, canvas.cameraTiles = specialTiles, grid, tiles -- (the same checks)
	canvas.cameraCards = function() return cards or nil end -- (the cards under the cameras: the same checks)
	canvas.cameraGroupHeads = groupHeads -- (and the group headings: Tools/offline/cameratoggles.lua)
	canvas.cameraTailTiles = tailTiles -- (General's Quick Cams and Controls rows: Dev/ShoulderCamTest.lua)
	canvas.cameraViewButtons = { run = run, copy = copy, rename = rename, delete = delete } -- (a camera's tab: Tools/offline/camerapagebuttons.lua)
	kit.AddControl(grid) -- (the page's Refresh runs as it's shown too)
	-- Off to another page (a camera tab's link to Scenes or Scripts, say):
	-- back here, it's the General tab again, the camera's tab closed.
	canvas:HookScript("OnHide", function()
		if openId then Pick(GENERAL) end
	end)

end
end) -- (ns.Module "cameras")
