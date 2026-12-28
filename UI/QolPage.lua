-- Cinematic > Settings > Quality of Life, one page (the mock Tools/qol-one-page-mock.src.html): the helpers in five lines
-- that open in place, then Fishing, your class, the Keyboard Map and Wheels, each with its switch. The last two open a view of
-- their own (QoL/KeyboardMap.lua, QoL/WheelsPage.lua). A view of UI/SettingsPage.lua's; the rows are UI/CardKit.lua's.
-- (One page since 2026-12-28; a hub of thirteen pages in the left list before.)
-- Made the first time it shows. Cost: nothing outside the open page, no loop. One event: UPDATE_BINDINGS, once made.
local _, ns = ...
local L = ns.L

-- The pages it was, by the names links, favorites and saved places still have (ns.OpenOptions): the view and the row
-- each is now, its name and icon as shown, and its switch. Out here: known with Quality of Life left out too.
local ICONS = "Interface\\Icons\\"
local function Wheel(label, icon, row)
	return { view = "wheels", row = row, label = label, icon = icon, key = "wheelsOn",
		set = function(on) if ns.SetWheelsOn then ns.SetWheelsOn(on) else ns.GetDB().wheelsOn = on end end }
end
local function Class(row, icon, key, Changed)
	return { view = "qol", row = row, label = row, icon = ICONS .. icon, key = key, changed = Changed }
end
local HELPERS = { view = "qol", label = "Quality of Life", icon = ICONS .. "INV_Misc_Bag_07" }
ns.QOL_PAGES = {
	["Quality of life"] = HELPERS, ["Quality of Life"] = HELPERS, ["Quality of life/Helpers"] = HELPERS, General = HELPERS,
	["Quality Settings"] = HELPERS,
	Fishing = Class("Fishing", "Trade_Fishing", "handleFishing"),
	Hunter = Class("Hunter", "INV_Weapon_Bow_07", "handleHunter", function()
		if ns.RefreshHunterFill then ns.RefreshHunterFill() end
		if ns.RefreshHunterPull then ns.RefreshHunterPull() end
	end),
	Druid = Class("Druid", "Ability_Druid_CatForm", "handleDruid", function()
		if ns.RefreshDruidProwl then ns.RefreshDruidProwl() end
	end),
	["Keyboard Map"] = { view = "map", label = "Keyboard Map", icon = ICONS .. "INV_Misc_Note_06", key = "keyboardMap",
		changed = function(on)
			if not on and ns.KeyboardMapClose then ns.KeyboardMapClose() end
			if ns.KeyboardMapChanged then ns.KeyboardMapChanged() end
		end },
	Wheels = Wheel("Wheels", ICONS .. "Spell_Nature_WispSplode"),
	["Quality of life/Wheels"] = Wheel("Wheels", ICONS .. "Spell_Nature_WispSplode"),
	["Master wheel"] = Wheel("Wheels", ICONS .. "Spell_Nature_WispSplode"),
	["Your wheels"] = Wheel("Wheels", ICONS .. "INV_Misc_Note_01"),
	["Camera wheel"] = Wheel("Camera Wheel", ICONS .. "INV_Misc_Spyglass_03", "camera"),
	["Menu wheel"] = Wheel("Menu Wheel", ICONS .. "INV_Misc_Gear_01", "menu"),
	["Marker wheel"] = Wheel("Marker Wheel", "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8", "marker"),
	["Ground marker wheel"] = Wheel("Ground Marker Wheel", "Interface\\TargetingFrame\\UI-RaidTargetingIcon_6", "world"),
	["Vision wheel"] = Wheel("Vision Wheel", ICONS .. "Ability_EyeOfTheOwl", "vision"),
}
-- One of them that's there to open on this client and character: its entry, or nil.
function ns.QolPage(name)
	local place = name and ns.QOL_PAGES[name]
	if not place or not ns.ModuleLoaded("qol") then return nil end
	if name == "Fishing" and not ns.ModuleLoaded("cameras") then return nil end -- (its code's the cameras')
	if name == "Hunter" and not ns.HunterHelpers() then return nil end
	if name == "Druid" and not ns.DruidHelpers() then return nil end
	if name == "Ground marker wheel" and not ns.hasWorldMarkerWheel then return nil end
	if name == "Camera wheel" and not ns.ModuleLoaded("cameras") then return nil end
	if name == "Vision wheel" and not ns.ModuleLoaded("visions") then return nil end
	return place
end
-- A page's switch turned on or off, as its row's is.
function ns.SetQolPage(place, on)
	if place.set then
		place.set(on)
	else
		ns.GetDB()[place.key] = on
		if place.changed then place.changed(on) end
	end
end
-- (Not on retail, which has no ammo. A class the game doesn't say yet keeps the row.)
function ns.HunterHelpers()
	return not ns.isRetail and (select(2, UnitClass("player")) or "HUNTER") == "HUNTER"
end
function ns.DruidHelpers()
	return ns.IsDruidPlayer and ns.IsDruidPlayer() and ns.DruidBarChoices and ns.DruidButtonChoices and true or false
end
-- Quality of Life switched, no reload (Modules.lua's ns.SyncPart): what each of its parts shows put up or away now.
function ns.PartSwitched(name, on)
	if name ~= "qol" then return end
	if not on then
		if ns.KeyboardMapClose then ns.KeyboardMapClose() end
		if ns.FishVolumeRestore then ns.FishVolumeRestore() end
		local calc = _G.CinematicTalentCalc
		if calc and calc:IsShown() then calc:Hide() end
	end
	for _, refresh in ipairs({ "RefreshTalentLink", "RefreshTalentCalc", "RefreshAhDressUp", "RefreshXpLeft", "RefreshPanelStrips",
		"RefreshHunterFill", "RefreshHunterPull", "RefreshDruidProwl", "ApplyWheelSwitches" }) do
		if ns[refresh] then ns[refresh]() end
	end
	ns.BumpSettings()
	if ns.SyncFeatureLoops then ns.SyncFeatureLoops() end
	if ns.settingsTab then ns.settingsTab.QolSwitched(on) end
	if ns.lowHealthKit then ns.lowHealthKit.Refresh() end
end
-- (Page switches before: "..." > Reset page leaves them as they are.)
ns.resetKeepsSwitches = ns.resetKeepsSwitches or {}
for _, key in ipairs({ "handleFishing", "handleHunter", "handleDruid", "keyboardMap", "wheelsOn", "wheelMasterOn", "wheelYoursOn",
	"wheelCameraOn", "wheelMenuOn", "wheelMarkerOn", "wheelWorldOn", "wheelVisionOn" }) do
	ns.resetKeepsSwitches[key] = true
end

if not (ns.CardPage and ns.SettingsKit) then return end
local AT = 224 -- (where a line's control starts, as on Settings)
local KEY_W = ns.SettingsKit.KEY_W

local function DB() return ns.GetDB() end
local function Now(name) -- (a function that's there only with its part)
	return function() if ns[name] then ns[name]() end end
end

-- What the two other views use too ---------------------------------------------------------------
-- A key to set on a line, at x: its first (more, set on the Keybinds page, stay).
function ns.SettingsKit.KeyAt(kit, action, x, label)
	return function(row)
		local button = kit.CreateKeybindButton(row, action, 1)
		button:SetSize(KEY_W, 22)
		button:SetPoint("LEFT", row, "LEFT", x, 0)
		button:SetFrameLevel(row:GetFrameLevel() + 2)
		button.searchLabel = label or row.label
		local none = "|cff808080" .. L["Not set"] .. "|r"
		function button.Words(key) return key or none end
		function button.Wanted() return true end
		return button
	end
end
-- A view's key buttons kept as the keys are.
function ns.SettingsKit.WatchKeys(kit, view, P)
	local function Read()
		kit.RefreshKeybinds()
		if ns.Flag(view:IsVisible()) then P.Layout() end
	end
	local events = CreateFrame("Frame", nil, view)
	events:RegisterEvent("UPDATE_BINDINGS")
	events:SetScript("OnEvent", Read)
	view:HookScript("OnShow", Read)
	view:HookScript("OnHide", kit.StopListening)
	kit.RefreshKeybinds()
end
-- A line's dropdown whose pick does something at once.
function ns.SettingsKit.Drop(P, kit, body, key, list, tip, changed)
	local field = { get = function() return DB()[key] end, set = function(value)
		DB()[key] = value
		if changed then changed(value) end
	end }
	kit.RecordKey(body, key)
	return function(row)
		local drop = P.Drop(field, list, tip)(row)
		drop.settingKey, P.controls[key] = key, drop
		return drop
	end
end
-- "2 on" in gold, or "Off".
function ns.SettingsKit.Count(keys)
	return function()
		local n = 0
		for _, key in ipairs(keys) do if DB()[key] then n = n + 1 end end
		if n == 0 then return L["Off"], false end
		return L["%d on"]:format(n), true
	end
end
local KeyAt, WatchKeys, Drop, Count = ns.SettingsKit.KeyAt, ns.SettingsKit.WatchKeys, ns.SettingsKit.Drop, ns.SettingsKit.Count

-- What casts with a pole equipped: ticks, each its own setting (Camera.lua: right-click, the keys bound to the game's
-- Interact with Target and Jump, the extra mouse buttons).
local CAST_WITH = { { "fishRightClickCast", "Right-click" }, { "fishInteractCast", "Interact key" }, { "fishJumpCast", "Jump key" },
	{ "fishMouse3Cast", "Middle mouse button" }, { "fishMouse4Cast", "Mouse button 4" }, { "fishMouse5Cast", "Mouse button 5" } }
local function Casts() -- (the gamepad's button waits as they do)
	for _, each in ipairs(CAST_WITH) do if DB()[each[1]] then return true end end
	return C_GamePad ~= nil and DB().fishGamepadCast and true or false
end
-- (By where the button sits: pads print different letters there.)
local PAD_BUTTONS = { { "PAD3", "Left face button (Xbox X)" }, { "PAD4", "Top face button (Xbox Y)" },
	{ "PAD1", "Bottom face button (Xbox A)" }, { "PAD2", "Right face button (Xbox B)" } }

local function CastMenu(P, kit, body, tip)
	return function(row)
		local ok, drop = ns.MenuDropdown(body)
		if not (ok and drop and drop.SetupMenu) then return nil end
		drop:SetParent(row)
		drop:SetWidth(230)
		drop:SetPoint("LEFT", row, "LEFT", AT, 0)
		drop:SetFrameLevel(row:GetFrameLevel() + 2)
		drop.searchLabel, drop.searchEdges = row.label, row.edges
		drop.settingKey = "fishRightClickCast" -- (its id for /cine find: the first tick's)
		drop.searchKeys = {}
		for i, each in ipairs(CAST_WITH) do drop.searchKeys[i] = { key = each[1], label = L[each[2]] } end
		drop:SetupMenu(function(_, root)
			for _, each in ipairs(CAST_WITH) do
				local key = each[1]
				-- (The game makes the menu at once, before the saved settings load.)
				root:CreateCheckbox(L[each[2]], function() return DB() ~= nil and DB()[key] and true or false end, function()
					DB()[key] = not DB()[key]
					P.Touched()
					kit.Refresh()
					return MenuResponse and MenuResponse.Refresh
				end)
			end
		end)
		if drop.SetSelectionText then
			drop:SetSelectionText(function()
				local ticked = {}
				for _, each in ipairs(CAST_WITH) do
					if DB() and DB()[each[1]] then ticked[#ticked + 1] = L[each[2]] end
				end
				return #ticked > 0 and table.concat(ticked, ", ") or L["Off"]
			end)
		end
		function drop:Refresh() self:GenerateMenu() end
		function drop.Wanted() return true end
		kit.AddControl(drop)
		kit.Tooltip(drop, tip)
		P.controls.fishRightClickCast = drop
		return drop
	end
end

local function FishingLines(P, kit, body, view, sub)
	local menus = MenuUtil and MenuUtil.CreateContextMenu and true or false -- (none on Classic Era)
	local castTip = L["With a fishing pole equipped, these cast Fishing when nothing is near."]
	view.Rec("Fishing", L["Casting"])
	if menus then
		for _, each in ipairs(CAST_WITH) do kit.RecordKey(body, each[1]) end
		sub:Line(L["Cast with"], { at = true, button = CastMenu(P, kit, body, castTip) })
	else
		for _, each in ipairs(CAST_WITH) do sub:Line(L[each[2]], { switch = { key = each[1], tip = castTip } }) end
	end
	sub:Line(L["Wait after a cast"], { when = Casts, slider = { key = "fishRecastDelay", min = 0, max = 3, step = 0.1, fmt = L["%.1f sec"] } })
	sub:Line(L["Pause after a miss"], { when = Casts, slider = { key = "fishMissPause", min = 0, max = 30, step = 1,
		tip = L["After a failed cast, right-click goes back to normal for this long."],
		fmt = function(value) return value == 0 and L["Off"] or L["%d sec"]:format(value) end } })
	sub:Line(L["Reel in the same way"], { switch = { key = "fishRightClickReel", tip = L["Reels in with the same click or key you cast with."] } })
	sub:Line(L["Hide the cast bar"], { switch = { key = "hideFishingCastBar" } })
	if C_GamePad then
		local function Pad() return DB().fishGamepadCast end
		sub:Line(L["Gamepad button casts too"], { switch = { key = "fishGamepadCast" } })
		if menus then
			local list = {}
			for i, each in ipairs(PAD_BUTTONS) do list[i] = { value = each[1], text = L[each[2]] } end
			sub:Line(L["Button"], { inner = true, when = Pad, at = true, button = Drop(P, kit, body, "fishGamepadKey", list) })
		else
			kit.RecordKey(body, "fishGamepadKey")
			for _, each in ipairs(PAD_BUTTONS) do
				sub:Line(L[each[2]], { inner = true, when = Pad, switch = { label = L[each[2]],
					get = function() return DB().fishGamepadKey == each[1] end, set = function() DB().fishGamepadKey = each[1] end } })
			end
		end
	end
	view.Rec("Fishing", L["Sound"])
	local function Loud() return DB().fishVolume end
	sub:Line(L["Louder while fishing"], { switch = { key = "fishVolume", tip = L["So you hear a bite."], set = function(on)
		DB().fishVolume = on
		if not on and ns.FishVolumeRestore then ns.FishVolumeRestore() end
	end } })
	sub:Line(L["Master volume"], { inner = true, when = Loud, slider = { key = "fishMasterVolume", min = 0, max = 100, step = 5, scale = 100 } })
	sub:Line(L["Sound effects"], { inner = true, when = Loud, slider = { key = "fishSfxVolume", min = 0, max = 100, step = 5, scale = 100,
		tip = L["The splash of a bite is a sound effect."] } })
	sub:Line(L["In the background too"], { inner = true, when = Loud, switch = { key = "fishVolumeBackground" } })
end

local function DruidLines(P, kit, body, view, sub)
	view.Rec("Druid")
	local menus = MenuUtil and MenuUtil.CreateContextMenu and true or false
	local Remake = Now("RefreshDruidProwl")
	-- (A key bound here only: no Bindings.xml row, which every class would see. The rows: Dev/DruidProwlTest.lua's.)
	ns.druidProwlKeyRow = sub:Line(L["Cat Form and Prowl"], { at = true, button = KeyAt(kit, ns.DRUID_PROWL_ACTION, AT) }).button
	for _, key in ipairs({ "druidProwlBar", "druidProwlButton", "druidProwlWhen" }) do kit.RecordKey(body, key) end
	if not menus then return end
	ns.druidProwlBarRow = sub:Line(L["Or the key of"], { at = true, button = Drop(P, kit, body, "druidProwlBar", ns.DruidBarChoices,
		L["On druids, this action bar slot's key does Cat Form, then Prowl. Your other characters keep it as it is."], Remake) }).button
	ns.druidProwlSlotRow = sub:Line(L["Slot"], { inner = true, at = true, when = function() return DB().druidProwlBar ~= "" end,
		button = Drop(P, kit, body, "druidProwlButton", ns.DruidButtonChoices, nil, Remake) }).button
	ns.druidProwlWhenRow = sub:Line(L["Prowl"], { at = true, button = Drop(P, kit, body, "druidProwlWhen", {
		{ value = "up", text = L["When you let go"] }, { value = "next", text = L["On your next press"] } },
		L["When you let go: held a moment, one press; a quick tap needs a second press. On your next press: always two presses."], Remake) }).button
end

local function HunterLines(sub, view)
	view.Rec("Hunter")
	if ns.isClassicEra then -- (Hunter.lua: WoW Forever has the game's own setting)
		sub:Line(L["Right click attack also uses Auto-shot"], { switch = { key = "hunterRightClickShot",
			tip = L["Right-clicking an enemy uses Auto Shot when it's far enough away."] } })
	end
	sub:Line(L["Smallest ammo stack first"], { switch = { key = "hunterAmmoSort", tip = L["After Clean Up Bags, so it's shot first."] } })
	sub:Line(L["Fill quiver button at vendors"], { switch = { key = "hunterQuiverFill" } })
	sub:Line(L["Show the pet frame when it isn't happy"], { switch = { key = "petUnhappyShow" } })
	sub:Line(L["Hide in camera modes"], { inner = true, when = function() return DB().petUnhappyShow end,
		switch = { key = "petUnhappyHideInCam", tip = L["The pet frame fades with the UI while a camera mode runs."] } })
end

-- The view: view, its frame (view.body, view.Rec); page: the Cinematic page's content; Go(name): another view.
function ns.MakeQolView(view, page, kit, Go)
	local body = view.body
	local P = ns.CardPage(kit, view.canvas, body, { tab = page, at = AT, on = function() return true end })
	local rows = {}
	P.rows = rows

	-- The helpers. (Their sections: what the profile parts and older shared codes call them.)
	local card = P.Card()
	local function Group(label, section, keys)
		view.Rec("Quality Settings", section)
		return card:Line(label, { opens = true, value = Count(keys) }).sub
	end
	local function Tick(sub, key, label, tip, changed, o)
		o = o or {}
		o.switch = { key = key, tip = tip, set = changed and function(on)
			DB()[key] = on
			changed()
		end or nil }
		return sub:Line(label, o)
	end
	local keys = { "centerPanels", "dragPanels", "reloadKeepWindows", not ns.isRetail and "ahDressUp" or nil }
	local sub = Group(L["Windows"], L["Windows"], keys)
	Tick(sub, "centerPanels", L["Open clear of your character"], L["Moves game windows away from the left edge so your character stays in view."])
	Tick(sub, "centerPanelsMiddle", L["Dead center"], L["Opens them in the very middle of the screen."], nil,
		{ inner = true, when = function() return DB().centerPanels end })
	Tick(sub, "dragPanels", L["Drag to move"], nil, Now("RefreshPanelStrips"), { button = function(row)
		local back = ns.SettingsKit.Link(kit, row, L["Put back"], L["Forget where you dragged the windows, so each opens in its usual place again."]
			.. " " .. L["Quest Vision's list of replies and its bubble too."], Now("ForgetPanelSpots"))
		back:SetPoint("RIGHT", row, "RIGHT", -86, 0)
		back:SetFrameLevel(row:GetFrameLevel() + 2)
		function back.Wanted() return DB().dragPanels and true or false end
		return back
	end })
	Tick(sub, "reloadKeepWindows", L["Stay open across a reload"])
	if not ns.isRetail then
		Tick(sub, "ahDressUp", L["Dressing room at the Auction House"],
			L["Ctrl+Click an auction to see it on you without the Auction House closing."], Now("RefreshAhDressUp"))
	end

	keys = { "dragEquipCharacter", not ns.isRetail and "talentLink" or nil, not ns.isRetail and "talentCalc" or nil }
	sub = Group(L["Gear and talents"], L["Gear and talents"], keys)
	Tick(sub, "dragEquipCharacter", L["Character window when dragging gear"], L["Opens the character window when you drag gear out of your bags."]
		.. (issecretvalue and "\n\n" .. L["Off by default because it can cause harmless errors in error-catching addons."] or ""))
	if not ns.isRetail then
		Tick(sub, "talentLink", L["Talents button when inspecting"], nil, Now("RefreshTalentLink"))
		Tick(sub, "talentCalc", L["Talent calculator"], L["A button on your talents window, to plan a build."], Now("RefreshTalentCalc"))
	end

	sub = Group(L["Chat"], L["Chat"], { "chatCopyButton", "chatHistory", "chatKeepTab" })
	Tick(sub, "chatCopyButton", L["Copy button"], L["An icon on chat windows to copy their text."])
	Tick(sub, "chatHistory", L["Keep history"], L["Chat windows bring back their last lines after a reload or login."])
	Tick(sub, "chatHistoryTime", L["With the time"], nil, nil, { inner = true, when = function() return DB().chatHistory end })
	Tick(sub, "chatKeepTab", L["Keep the tab picked"], L["The chat tab you had picked is picked again after a reload or login."])

	-- (The zoom is Camera.lua's: none with Cameras left out.)
	local zoom = ns.ModuleLoaded("cameras")
	keys = { "reloadButton", "addonListAll", zoom and "loginZoom" or nil }
	sub = Group(L["Login and reload"], L["Login and reload"], keys)
	if zoom then
		Tick(sub, "loginZoom", L["Reset the zoom"], L["The camera zooms to one distance when you log in or reload."])
		sub:Line(L["Zoom to"], { inner = true, when = function() return DB().loginZoom end,
			slider = { key = "loginZoomDistance", min = 2, max = 39, step = 0.5, fmt = L["%.1f yards"] } })
	end
	Tick(sub, "reloadButton", L["Reload button on the screen"], L["A button at the top of the screen that reloads the UI in one click."])
	Tick(sub, "addonListAll", L["AddOns list starts on All"], L["The game's AddOns list starts on All instead of just this character."])

	sub = Group(L["Text on screen"], L["Text on screen"], { "xpLeft", "hideCombatText" })
	Tick(sub, "xpLeft", L["XP left to level"], nil, Now("RefreshXpLeft"))
	Tick(sub, "hideCombatText", L["Hide combat text out of combat"], L["In CineMode."])

	-- The rest, each with a switch of its own.
	card = P.Card({ gap = 12 })
	local function Part(name, o)
		local place = ns.QOL_PAGES[name]
		o.switch = { key = place.key, tip = o.tip, set = function(on) ns.SetQolPage(place, on) end }
		rows[name] = card:Line(L[place.label], o)
		return rows[name].sub
	end
	if ns.QolPage("Fishing") then
		view.Rec("Fishing")
		FishingLines(P, kit, body, view, Part("Fishing", { opens = true }))
	end
	if ns.QolPage("Hunter") then
		view.Rec("Hunter")
		HunterLines(Part("Hunter", { opens = true }), view)
	end
	if ns.QolPage("Druid") then
		view.Rec("Druid")
		DruidLines(P, kit, body, view, Part("Druid", { opens = true, tip = L["Cat Form, then Prowl, on one key."] }))
	end
	local function Leads(name, to, tip)
		local place = ns.QOL_PAGES[name]
		view.Rec(name)
		Part(name, { go = function() Go(to) end, goWhen = function() return DB()[place.key] end, tip = tip })
	end
	Leads("Keyboard Map", "map", L["Your keyboard on screen, showing what each key does."])
	Leads("Master wheel", "wheels", L["Icons round the cursor for your cameras, menus, markers and commands."])

	function view.OpenRow(name) if name and rows[name] and rows[name].switch.On() then P.Open(rows[name], true) end end
	-- (A Reset puts the ticks back: what each draws, drawn again.)
	kit.OnReset(view.rec, function()
		for _, name in ipairs({ "RefreshTalentLink", "RefreshTalentCalc", "RefreshAhDressUp", "RefreshXpLeft", "RefreshPanelStrips",
			"RefreshHunterFill", "RefreshHunterPull", "RefreshDruidProwl" }) do Now(name)() end
	end)
	P.Done("Quality of Life")
	WatchKeys(kit, view, P)
	return P
end
