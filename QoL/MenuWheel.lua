-- Cinematic: the menu wheel. Like the camera wheel, but its icons are the
-- game's micro menu buttons (character, spellbook, quest log...), so its
-- windows are in reach with the UI hidden. Holding its key brings up the ring
-- round the cursor: point at one and let go to open that window. Letting go
-- in the middle leaves the wheel up to click one; clicking elsewhere, Escape
-- or the key again puts it away.
--
-- It mirrors the bar: only the buttons the game shows on this client, in the
-- bar's order. A pick clicks the real button through a secure button (as if
-- you'd clicked it yourself), so the windows it opens aren't tainted. It
-- works in a fight too: opening, picking and closing run as secure snippets
-- (the only code that may show or click secure frames then), and the ring is
-- laid out before the fight. Our own code only draws: names, glow, fade.
--
-- With "Gamepad menu look" on (menuWheelPad, Forever), the same key brings up
-- the game's gamepad menu as we draw it, from its art: its three pages of
-- eight places, turned with the mouse wheel. The game's own menu can't be
-- shown from an addon: it taints bars and windows (Tools/tests/gamepad-menu-key.md).
-- luacheck: read globals DISABLED_FONT_COLOR FRAME_LABEL_MAIN_MENU
local ADDON_NAME, ns = ...
local CreateFrame = ns.TimedFile("QoL/MenuWheel.lua")
local L = ns.L

-- Where the game's gamepad wheel puts things (place 1 east, the rest
-- counter-clockwise), outside the module: Quick Cams' wheel reads them too
-- (Camera/QuickCams.lua).
-- Each place's middle from the art's: the game's (the diagonals' 112 is its
-- own number, not 150 at 45 degrees). Its icon sits PAD_PULL toward the
-- middle from there, and that pull is scaled by the icon's own fit (57 over
-- its art): the game's SegmentIcon:SetScale.
local PAD_SEG = { { 150, 0 }, { 112, 112 }, { 0, 150 }, { -112, 112 }, { -150, 0 }, { -112, -112 }, { 0, -150 }, { 112, -112 } }
local PAD_PULL = 50
local function PadPlace(i)
	local angle = math.rad((i - 1) * 45)
	return math.cos(angle), math.sin(angle)
end
ns.PadWheel = {
	radius = 232, -- the art's outer edge
	-- (Where each name sits from its icon, by place: the game's.)
	text = { { 60, 0 }, { 30, 45 }, { 0, 60 }, { -30, 45 }, { -60, 0 }, { -30, -45 }, { 0, -60 }, { 30, -45 } },
	Place = PadPlace,
	-- Where a place's icon sits from the art's middle, for the icon's fit
	-- scale (the game's: its middle, less the pull along the place's angle).
	IconAt = function(i, scale)
		local x, y = PadPlace(i)
		return PAD_SEG[i][1] - PAD_PULL * scale * x, PAD_SEG[i][2] - PAD_PULL * scale * y
	end,
}

ns.Module("qol", function() -- (Quality of Life, Modules.lua: left out, none of this runs)

-- Each button the game might have (in the bar's order, for a client whose
-- buttons have no layoutIndex). The wheel shows the button's own art; our
-- icon is for one that has none.
local BUTTONS = {
	-- (On Classic this one acts on mouse down/up, not a click: where it has no
	-- OnClick, the slot opens the window itself.)
	{ name = "CharacterMicroButton", portrait = true, open = function() ToggleCharacter("PaperDollFrame") end },
	{ name = "ProfessionMicroButton", icon = "Interface\\Icons\\Trade_BlackSmithing" },
	{ name = "PlayerSpellsMicroButton", icon = "Interface\\Icons\\INV_Misc_Book_09" },
	{ name = "SpellbookMicroButton", icon = "Interface\\Icons\\INV_Misc_Book_09" },
	{ name = "TalentMicroButton", icon = "Interface\\Icons\\Ability_Marksmanship" },
	{ name = "AchievementMicroButton", icon = "Interface\\Icons\\Achievement_General" },
	{ name = "LegacyMicroButton", icon = "Interface\\Icons\\INV_Shield_06" },
	{ name = "QuestLogMicroButton", icon = "Interface\\Icons\\INV_Scroll_03" },
	{ name = "HousingMicroButton", icon = "Interface\\Icons\\INV_Misc_Key_03" },
	{ name = "SocialsMicroButton", icon = "Interface\\Icons\\INV_Misc_GroupNeedMore" },
	{ name = "GuildMicroButton", icon = "Interface\\Icons\\INV_Shirt_GuildTabard_01" },
	{ name = "LFDMicroButton", icon = "Interface\\Icons\\INV_Misc_GroupLooking" },
	{ name = "LFGMicroButton", icon = "Interface\\Icons\\INV_Misc_GroupLooking" },
	{ name = "PVPMicroButton", icon = "Interface\\Icons\\INV_BannerPVP_02" },
	{ name = "CollectionsMicroButton", icon = "Interface\\Icons\\Ability_Mount_RidingHorse" },
	{ name = "EJMicroButton", icon = "Interface\\Icons\\INV_Misc_Map_01" },
	{ name = "WorldMapMicroButton", icon = "Interface\\Icons\\INV_Misc_Map02" },
	{ name = "HelpMicroButton", icon = "Interface\\Icons\\INV_Misc_QuestionMark" },
	{ name = "StoreMicroButton", icon = "Interface\\Icons\\INV_Misc_Coin_01" },
	-- (Clicking this one does nothing: the game's only acts with the mouse
	-- over it, or on Classic on mouse down/up. The slot opens the menu itself.)
	{ name = "MainMenuMicroButton", icon = "Interface\\Icons\\INV_Misc_Gear_01", gameMenu = true },
}
local KEY_BUTTON = "CinematicMenuWheelButton" -- its key binding clicks this
local AREA = "CinematicMenuWheelArea" -- the click-catcher (Escape clicks it too)
local MASK = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Textures\\RoundIcon" -- soft rounded corners
local CIRCLE = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask" -- (a round mask every client has)
local MIN_RADIUS = 110 -- from the middle to each icon's centre (UI units); more for many icons
local ICON_SIZE = 52
local ICON_GAP = 14    -- at least this between icons round the ring
local PICKED_SCALE = 1.25
local DEAD_ZONE = 64   -- the cursor this near the middle picks nothing (the middle circle)
local FADE_TIME = 0.12
-- (The middle lights up while the cursor's in it: nothing picked, so letting
-- go there leaves the wheel up.)
local HUB_COLOR = { 0, 0, 0, 0.5 }
local HUB_LIT = { 0.45, 0.36, 0.12, 0.6 }

-- The gamepad menu's look. Its pages (left, middle, right) and places are the
-- game's (GamepadRadial.lua): place 1 east, the rest counter-clockwise. A
-- place opens by clicking its button (macro: by /click, for one that isn't a
-- micro button; text: by that macro line: Chat opens the chat box (q: a bare
-- /s did nothing), PvP is /pvp). Left out: View
-- Buffs (it only focuses the gamepad cursor), Minimap Settings (its menu
-- doesn't open from a secure click), and the legends (LB/RB, d-pad bar),
-- which are for a controller.
local PAGER = "CinematicMenuWheelPager" -- the mouse wheel clicks this
local PAD_ATLAS = "gamepad-radial-menu-"
local PAD_ICON = "gamepad-radial-icon-"
local PAD_RADIUS = ns.PadWheel.radius
local PadPlace, PadIconAt, PAD_TEXT = ns.PadWheel.Place, ns.PadWheel.IconAt, ns.PadWheel.text
local PAD_HEADER = 318   -- the header's middle above the wheel's (the game's)
local PAD_DOTS = 278     -- the page dots'
local PAD_HOME = 2       -- the middle page, where it opens
local PAD_PAGES = {
	{
		[1] = { name = "LFDMicroButton", icon = "groupfinder", label = "GROUP_FINDER" },
		[2] = { name = "LegacyMicroButton", icon = "legacy", label = "LEGACY" },
		[3] = { name = "StoreMicroButton", icon = "shop", label = "SHOP" },
		[4] = { name = "GuildMicroButton", icon = "communities", label = "GUILD" },
		[5] = { name = "QuickJoinToastButton", macro = true, icon = "social", label = "SOCIAL" },
		[8] = { name = "CollectionsMicroButton", icon = "collections", label = "COLLECTIONS" },
	},
	{
		[1] = { name = "MainMenuBarBackpackButton", macro = true, icon = "bags", label = "BAGS" },
		[2] = { name = "ProfessionMicroButton", icon = "professions", label = "PROFESSIONS" },
		[3] = { name = "CharacterMicroButton", icon = "character", label = "CHARACTER" },
		[4] = { name = "TalentMicroButton", icon = "talents", label = "TALENTS" },
		[5] = { name = "QuestLogMicroButton", icon = "quests", label = "QUEST_MAPS" },
		[6] = { text = "/run ChatFrame_OpenChat('')", icon = "chat", label = "CHAT" },
		[7] = { name = "MainMenuMicroButton", gameMenu = true, icon = "gamemenu", label = "GAME_MENU" },
		[8] = { name = "SpellbookMicroButton", icon = "spellbook", label = "SPELLBOOK" },
	},
	{
		[1] = { name = "TimeManagerClockButton", macro = true, icon = "stopwatch", label = "CLOCK" },
		[2] = { name = "GameTimeFrame", macro = true, icon = "calendar", label = "CALENDAR" },
		[5] = { text = "/pvp", atlas = "Crosshair_PVP_128", label = "PVP" },
	},
}
-- A place with no button of its own (a typed command) is always usable.
local PAD_ALWAYS = { IsEnabled = function() return true end }

local wheel, disc, hub, centerText, stateText, keyButton, area, gameMenuButton, pager
local padFrame           -- the gamepad look's art, made the first time it's on
local padShown = { {}, {}, {} } -- by page and place: what's there as last laid out
local drawnPage          -- the page the art shows now, or nil (to draw again)
local isPad = false      -- as last laid out
local slots = {}         -- secure buttons, one per button the bar could have
local shown = {}         -- the bar's buttons as last laid out, by slot
local openButtons = {}   -- by slot: what it clicks for a button with no OnClick
local radius = MIN_RADIUS
local picked             -- the slot the cursor points at, or nil

-- The disc's edge: a click past it picks nothing.
local function OuterRadius()
	return radius + ICON_SIZE * 0.85
end

local function CursorFromMiddle()
	local x, y = GetCursorPosition()
	local scale = wheel:GetEffectiveScale()
	local cx, cy = wheel:GetCenter()
	if not cx then
		return 0, 0
	end
	return x / scale - cx, y / scale - cy
end

-- The game's buttons now on the bar, in its order. Where the bar numbers
-- its buttons (layoutIndex), only those: the game makes some it leaves off
-- the bar (Forever's Adventure Guide), and clicking those errors.
local function BarButtons()
	local list = {}
	local numbered = false
	for i, entry in ipairs(BUTTONS) do
		local button = _G[entry.name]
		if type(button) == "table" and button.IsShown and ns.Flag(button:IsShown()) then
			local index = button.layoutIndex
			numbered = numbered or type(index) == "number"
			list[#list + 1] = { entry = entry, button = button, order = type(index) == "number" and index or nil, i = i }
		end
	end
	for i = #list, 1, -1 do
		local item = list[i]
		if numbered and not item.order then
			table.remove(list, i)
		else
			item.order = item.order or item.i
		end
	end
	table.sort(list, function(a, b) return a.order < b.order end)
	return list
end

-- The button's name as its tooltip gives it, in the game's language (less
-- the key in brackets).
local function ButtonLabel(button, entry)
	local text = button.tooltipText
	if type(text) == "string" then
		text = text:gsub("|c%x%x%x%x%x%x%x%x.-|r", ""):gsub("|n.*", ""):match("^%s*(.-)%s*$")
		if text ~= "" then
			return text
		end
	end
	return (entry.name:gsub("MicroButton$", ""))
end

-- "Gamepad menu look" is on, on a client that has its art.
local function PadOn()
	return ns.db ~= nil and ns.db.menuWheelPad == true and C_Texture and C_Texture.GetAtlasInfo
		and C_Texture.GetAtlasInfo(PAD_ATLAS .. "wheelbg") ~= nil or false
end

local function CanOpen(button)
	return ns.Flag(button:IsEnabled())
end

-- Its window is open (the game shows its button pushed in then).
local function IsOpen(button)
	local state = button.GetButtonState and button:GetButtonState()
	return type(state) == "string" and state == "PUSHED"
end

-- (The art grows, not the secure button: that can't change in a fight.)
local function SizeSlot(slot, size)
	slot.art:SetSize(size, size)
	slot.glow:SetSize(size + 10, size + 10)
	slot.ring:SetSize(size + 6, size + 6)
end

local function PadSound(key)
	local sound = SOUNDKIT and SOUNDKIT[key]
	if sound then
		PlaySound(sound)
	end
end

-- The highlight on a place (grey on one that can't open now).
local function PadHighlight(index)
	local light = padFrame.light
	if not index then
		light:Hide()
		return
	end
	local x, y = PadPlace(index)
	light:ClearAllPoints()
	light:SetPoint("CENTER", padFrame, "CENTER", 150 * x, 150 * y)
	light:SetRotation(math.rad((index - 1) * 45 - 270))
	local item = drawnPage and padShown[drawnPage][index]
	light:SetDesaturated(not (item and CanOpen(item.button)))
	light:Show()
end

local function Pick(index)
	if isPad then
		if picked ~= index then
			picked = index
			PadHighlight(index)
			if index then
				PadSound("GAMEPAD_RADIAL_MENU_HIGHLIGHT")
			end
		end
		return
	end
	if picked == index then
		return
	end
	if picked and slots[picked] then
		SizeSlot(slots[picked], ICON_SIZE)
		slots[picked].glow:Hide()
	end
	picked = index
	hub:SetColorTexture(unpack(index and HUB_COLOR or HUB_LIT))
	if index and slots[index] then
		SizeSlot(slots[index], ICON_SIZE * PICKED_SCALE)
		slots[index].glow:Show()
	end
end

local function UpdateText()
	local item = picked and shown[picked]
	centerText:SetText(item and item.label or L["Menu wheel"])
	if item and IsOpen(item.button) then
		stateText:SetText(L["open: pick it to close it"])
	elseif item and not CanOpen(item.button) then
		stateText:SetText(L["can't open now"])
	else
		stateText:SetText("")
	end
end

-- A place's look as its button is now: greyed where it can't open.
local function PadState(i, item)
	local segment = padFrame.places[i]
	local usable = CanOpen(item.button)
	segment.icon:SetDesaturated(not usable)
	segment.off:SetShown(not usable)
	local color = usable and NORMAL_FONT_COLOR or DISABLED_FONT_COLOR
	segment.text:SetTextColor(color.r, color.g, color.b)
end

local function PadDraw(page)
	drawnPage = page
	for i, segment in ipairs(padFrame.places) do
		local item = padShown[page][i]
		if item then
			local atlas = item.atlas or (PAD_ICON .. item.icon)
			local info = C_Texture.GetAtlasInfo(atlas)
			if info and info.width > 0 and info.height > 0 then
				local scale = math.min(57 / info.width, 57 / info.height)
				segment.icon:SetAtlas(atlas)
				segment.icon:SetSize(info.width * scale, info.height * scale)
				segment.icon:ClearAllPoints()
				segment.icon:SetPoint("CENTER", padFrame, "CENTER", PadIconAt(i, scale))
			end
			segment.text:SetText(item.title)
			PadState(i, item)
		end
		segment.icon:SetShown(item ~= nil)
		segment.text:SetShown(item ~= nil)
		if not item then
			segment.off:Hide()
		end
	end
	for p, dot in ipairs(padFrame.dots) do
		dot:SetAtlas("gamepad-radialgamemenu-cursorbg-" .. (p == page and "neutral" or "inactive"))
		dot:SetSize(15, 15)
	end
	PadHighlight(picked)
end

local function Refresh()
	if isPad then
		if drawnPage then
			for i, item in pairs(padShown[drawnPage]) do
				PadState(i, item)
			end
		end
		return
	end
	for i, item in ipairs(shown) do
		local slot = slots[i]
		local open, usable = IsOpen(item.button), CanOpen(item.button)
		slot.ring:SetShown(open)
		for _, texture in ipairs({ slot.under, slot.icon }) do
			texture:SetDesaturated(not open and not usable)
			texture:SetAlpha((open or usable) and 1 or 0.5)
		end
	end
	UpdateText()
end

-- The character slot: your portrait, over your class icon (shown if the
-- portrait doesn't draw, as on Forever until it's set again once visible).
local function SetPortrait(slot)
	local _, class = UnitClass("player")
	local coords = CLASS_ICON_TCOORDS and type(class) == "string" and CLASS_ICON_TCOORDS[class]
	if coords then
		slot.under:SetTexture("Interface\\TargetingFrame\\UI-Classes-Circles")
		slot.under:SetTexCoord(unpack(coords))
		slot.under:Show()
	end
	if SetPortraitTexture then
		SetPortraitTexture(slot.icon, "player")
		slot.icon:SetTexCoord(0, 1, 0, 1)
	end
end

local function SetIcon(slot, entry, button)
	local icon = slot.icon
	slot.under:Hide()
	if entry.portrait then
		SetPortrait(slot)
		return
	end
	-- The button's own art first, so the wheel looks like the bar.
	local normal = button.GetNormalTexture and button:GetNormalTexture()
	local atlas = normal and normal.GetAtlas and normal:GetAtlas()
	local file = normal and normal:GetTexture()
	if type(atlas) == "string" and atlas ~= "" then
		icon:SetAtlas(atlas)
	elseif type(file) == "number" or (type(file) == "string" and file ~= "") then
		icon:SetTexture(file)
		icon:SetTexCoord(normal:GetTexCoord())
	-- (SetTexture says false for a file this client doesn't have.)
	elseif entry.icon and icon:SetTexture(entry.icon) ~= false then
		icon:SetTexCoord(0.07, 0.93, 0.07, 0.93) -- (trims the icon's own edge)
	else
		icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
		icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	end
end

-- The gamepad menu's art, ours: made once.
local function PadMake()
	padFrame = CreateFrame("Frame", nil, wheel)
	padFrame:SetPoint("CENTER")
	padFrame:SetSize(PAD_RADIUS * 2, PAD_RADIUS * 2)
	padFrame:SetFrameLevel(wheel:GetFrameLevel() + 5)
	local function Art(atlas, sublevel, native)
		local texture = padFrame:CreateTexture(nil, "OVERLAY", nil, sublevel)
		texture:SetAtlas(PAD_ATLAS .. atlas, native)
		return texture
	end
	padFrame.bg = Art("wheelbg", -3, true)
	padFrame.bg:SetPoint("CENTER")
	padFrame.light = Art("selected", -2, true)
	padFrame.light:Hide()
	local header = padFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	header:SetPoint("CENTER", 0, PAD_HEADER)
	header:SetText(FRAME_LABEL_MAIN_MENU or L["Menu wheel"])
	header:SetTextColor(1, 1, 1)
	Art("toptext", -2, true):SetPoint("TOP", header, "BOTTOM", 0, 4)
	padFrame.dots, padFrame.places = {}, {}
	for p = 1, #PAD_PAGES do
		local dot = padFrame:CreateTexture(nil, "OVERLAY")
		dot:SetPoint("CENTER", (p - 2) * 20, PAD_DOTS)
		padFrame.dots[p] = dot
	end
	for i = 1, 8 do
		local x, y = PadPlace(i)
		local off = Art("disabled", -1, true)
		off:SetPoint("CENTER", 150 * x, 150 * y)
		off:SetRotation(math.rad((i - 1) * 45 - 270))
		local icon = padFrame:CreateTexture(nil, "OVERLAY", nil, 1)
		icon:SetPoint("CENTER", PadIconAt(i, 0.45))
		local text = padFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		text:SetSize(80, 40)
		text:SetPoint("CENTER", icon, "CENTER", PAD_TEXT[i][1], PAD_TEXT[i][2])
		padFrame.places[i] = { icon = icon, text = text, off = off }
	end
end

-- What a place's secure buttons do (nothing, where the game has no such
-- button).
local function PadAttributes(key, item)
	local kind, target, text
	if item and item.text then
		kind, text = "macro", item.text
	elseif item and item.macro then
		kind, text = "macro", "/click " .. item.name
	elseif item then
		kind, target = "click", item.gameMenu and gameMenuButton or item.button
	end
	for _, secure in ipairs({ keyButton, area }) do
		secure:SetAttribute("type-" .. key, kind)
		secure:SetAttribute("clickbutton-" .. key, target)
		secure:SetAttribute("macrotext-" .. key, text)
	end
end

local function PadTitle(item)
	local title = _G["RADIAL_LABEL_" .. item.label]
	if type(title) == "string" then
		return title
	end
	return item.text and item.label or ButtonLabel(item.button, item)
end

-- The gamepad menu's places the game has buttons for, by page and place.
local function PadList()
	local pages = {}
	for p, entries in ipairs(PAD_PAGES) do
		pages[p] = {}
		for i, entry in pairs(entries) do
			local button = entry.text and PAD_ALWAYS or _G[entry.name]
			-- (A micro button the client keeps off its bar stays out, and a
			-- place whose art this client lacks.)
			local art = not entry.atlas or C_Texture.GetAtlasInfo(entry.atlas)
			if type(button) == "table" and art and (entry.macro or entry.text or ns.Flag(button:IsShown())) then
				local item = { name = entry.name, macro = entry.macro, gameMenu = entry.gameMenu,
					icon = entry.icon, label = entry.label, button = button,
					text = entry.text, atlas = entry.atlas }
				item.title = PadTitle(item)
				pages[p][i] = item
			end
		end
	end
	return pages
end

local function PadBuild()
	if not padFrame then
		PadMake()
	end
	padShown = PadList()
	for p = 1, #PAD_PAGES do
		for i = 1, 8 do
			PadAttributes("p" .. p .. "s" .. i, padShown[p][i])
		end
	end
	for _, slot in ipairs(slots) do
		slot:Hide()
	end
	drawnPage = nil
end

-- The parts only one look has.
local function ShowLook()
	for _, part in ipairs({ disc, hub, centerText, stateText }) do
		part:SetShown(not isPad)
	end
	if padFrame then
		padFrame:SetShown(isPad)
	end
	wheel:SetAttribute("pad", isPad or nil)
end

-- Lays the ring out for the buttons on the bar now (they change with level,
-- guild, game rules...). Out of a fight only: in one, the last layout stays.
local function Build()
	if InCombatLockdown() then
		return
	end
	-- (Not in UIParent, so it shows with the UI hidden: scaled like it.)
	wheel:SetScale(UIParent:GetEffectiveScale())
	isPad = PadOn()
	picked = nil
	-- (The gamepad look's header stands above the ring: kept on screen too.)
	wheel:SetClampRectInsets(0, 0, isPad and PAD_HEADER + 20 - PAD_RADIUS or 0, 0)
	if isPad then
		PadBuild()
		ShowLook()
		radius = PAD_RADIUS - ICON_SIZE * 0.85 -- (OuterRadius: the art's edge)
		wheel:SetSize(PAD_RADIUS * 2, PAD_RADIUS * 2)
		wheel:SetAttribute("outer", PAD_RADIUS)
		wheel:SetAttribute("count", 8)
		return
	end
	ShowLook()
	local list = BarButtons()
	wipe(shown)
	local count = math.min(#list, #slots)
	-- (Wider for many icons, so they don't touch.)
	radius = math.max(MIN_RADIUS, count * (ICON_SIZE + ICON_GAP) / (2 * math.pi))
	local size = (radius + ICON_SIZE) * 2
	wheel:SetSize(size, size)
	disc:SetSize(OuterRadius() * 2, OuterRadius() * 2)
	wheel:SetAttribute("outer", OuterRadius())
	wheel:SetAttribute("count", count)
	for i, slot in ipairs(slots) do
		local item = i <= count and list[i]
		if item then
			item.label = ButtonLabel(item.button, item.entry)
			shown[i] = item
			SetIcon(slot, item.entry, item.button)
			local angle = math.rad(90 - (i - 1) * 360 / count)
			slot:ClearAllPoints()
			slot:SetPoint("CENTER", wheel, "CENTER", radius * math.cos(angle), radius * math.sin(angle))
			local target = item.button
			if item.entry.gameMenu then
				target = gameMenuButton
			elseif item.entry.open and not item.button:GetScript("OnClick") then
				openButtons[i] = openButtons[i] or CreateFrame("Button") -- (no size: never seen)
				openButtons[i]:SetScript("OnClick", item.entry.open)
				target = openButtons[i]
			end
			keyButton:SetAttribute("clickbutton-slot" .. i, target)
			area:SetAttribute("clickbutton-slot" .. i, target)
			slot:Show()
		else
			keyButton:SetAttribute("clickbutton-slot" .. i, nil)
			area:SetAttribute("clickbutton-slot" .. i, nil)
			slot:Hide()
		end
	end
end

-- Which slot the cursor points at: the nearest by angle, once it's out of
-- the dead zone in the middle (and, for a click, still on the disc). (The
-- secure snippets below work it out the same way.)
local function SlotAtCursor(clicking)
	local count = isPad and 8 or #shown
	if count == 0 then
		return nil
	end
	local x, y = CursorFromMiddle()
	local outer = OuterRadius()
	if x * x + y * y < DEAD_ZONE * DEAD_ZONE or (clicking and x * x + y * y > outer * outer) then
		return nil
	end
	if isPad then
		return math.floor((math.deg(math.atan2(y, x)) % 360 + 22.5) / 45) % 8 + 1
	end
	local step = 360 / count
	-- (Slot 1 straight up, the rest round clockwise.)
	local angle = (90 - math.deg(math.atan2(y, x))) % 360
	return math.floor((angle + step / 2) / step) % count + 1
end

-- With the UI hidden, a window wouldn't show: it's brought back first.
local function ShowUIFor(index)
	local item
	if isPad then
		item = index and padShown[wheel:GetAttribute("page") or PAD_HOME][index]
	else
		item = index and shown[index]
	end
	if item and CanOpen(item.button) and not UIParent:IsShown() then
		ns.ToggleUI()
	end
end

-- What the game menu's slot clicks: does what the game's button does.
gameMenuButton = CreateFrame("Button") -- (no size: never seen)
gameMenuButton:SetScript("OnClick", function()
	if GameMenuFrame:IsShown() then
		PlaySound(SOUNDKIT.IG_MAINMENU_QUIT)
		HideUIPanel(GameMenuFrame)
		return
	end
	if AreAllPanelsDisallowed and AreAllPanelsDisallowed() then
		return
	end
	if SettingsPanel and SettingsPanel:IsShown() then
		SettingsPanel:Close(true) -- (true: not back to the Game Menu, blocked for addons)
	end
	CloseMenus()
	CloseAllWindows()
	PlaySound(SOUNDKIT.IG_MAINMENU_OPEN)
	ShowUIPanel(GameMenuFrame)
end)
-- (For /cine debug padclose wheel: the game menu slot's button, clicked as the wheel does.)
function ns.MenuWheelGameMenuButton() return gameMenuButton end
-- (For /cine debug wheelpad: the gamepad look's art and its eight places, to
-- measure against the game's own.)
function ns.MenuWheelPadFrame() return padFrame end

-- The wheel (secure, so the snippets can show, place and hide it in a fight;
-- outside UIParent, so it shows with the UI hidden): icons round a dark
-- disc, names in the middle.
-- (Opened from the master wheel's snippet as well: MarkerWheel.lua gives it
-- the handler.)
wheel = CreateFrame("Frame", "CinematicMenuWheel", nil, "SecureHandlerShowHideTemplate, SecureHandlerAttributeTemplate")
wheel:SetFrameStrata("FULLSCREEN_DIALOG")
wheel:SetClampedToScreen(true) -- (it opens round the cursor, kept on screen)
wheel:SetSize((MIN_RADIUS + ICON_SIZE) * 2, (MIN_RADIUS + ICON_SIZE) * 2)
wheel:SetPoint("CENTER", UIParent)
wheel:SetAttribute("count", 0)
wheel:SetAttribute("deadzone", DEAD_ZONE)
wheel:SetAttribute("outer", OuterRadius())
wheel:Hide()

disc = wheel:CreateTexture(nil, "BACKGROUND")
disc:SetPoint("CENTER")
disc:SetColorTexture(0, 0, 0, 0.55)
hub = wheel:CreateTexture(nil, "BORDER")
hub:SetPoint("CENTER")
hub:SetSize(DEAD_ZONE * 2, DEAD_ZONE * 2)
hub:SetColorTexture(unpack(HUB_LIT)) -- (nothing picked yet)
if wheel.CreateMaskTexture then
	for _, texture in ipairs({ disc, hub }) do
		local mask = wheel:CreateMaskTexture()
		mask:SetAllPoints(texture)
		mask:SetTexture(CIRCLE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		texture:AddMaskTexture(mask)
	end
end

centerText = wheel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
centerText:SetPoint("CENTER", 0, 6)
centerText:SetWidth(DEAD_ZONE * 2 - 10)
stateText = wheel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
stateText:SetPoint("TOP", centerText, "BOTTOM", 0, -3)
stateText:SetWidth(DEAD_ZONE * 2 - 10)

-- The click-catcher: the whole screen, under the icons. It only takes the
-- mouse once the key's let go in the middle; then a click opens the slot the
-- cursor points at (the lit one: all its slice of the disc, not just its
-- icon, which is drawn bigger than any button could be), and a click in the
-- middle or off the disc puts the wheel away. The snippets also measure the
-- cursor with it.
area = CreateFrame("Button", AREA, wheel, "SecureActionButtonTemplate")
area:SetAllPoints(WorldFrame)
area:SetFrameLevel(wheel:GetFrameLevel())
area:RegisterForClicks("AnyUp")
-- (Acts as the click comes up, which is all it hears: else, with the game's
-- "act on key down" setting on, it waits for a down that never comes.)
area:SetAttribute("useOnKeyDown", false)
for i = 1, #BUTTONS do
	area:SetAttribute("type-slot" .. i, "click")
end
area:SetScript("PreClick", function(_, button)
	if button ~= "Escape" then
		ShowUIFor(SlotAtCursor(true))
	end
end)
area:EnableMouse(false)
wheel:SetFrameRef("area", area)

-- The icons: just art, made now, as many as the bar could have. What they
-- click is the key's button's and the catcher's, as the "button" slotN.
for i = 1, #BUTTONS do
	local slot = CreateFrame("Frame", nil, wheel)
	slot:SetSize(ICON_SIZE, ICON_SIZE)
	slot:SetFrameLevel(wheel:GetFrameLevel() + 5)
	local art = CreateFrame("Frame", nil, slot)
	art:SetPoint("CENTER")
	art:SetSize(ICON_SIZE, ICON_SIZE)
	local glow = art:CreateTexture(nil, "BACKGROUND")
	glow:SetPoint("CENTER")
	glow:SetSize(ICON_SIZE + 10, ICON_SIZE + 10)
	glow:SetColorTexture(1, 0.82, 0.3, 0.9)
	glow:Hide()
	local ring = art:CreateTexture(nil, "BORDER") -- its window is open
	ring:SetPoint("CENTER")
	ring:SetSize(ICON_SIZE + 6, ICON_SIZE + 6)
	ring:SetColorTexture(0.3, 0.9, 0.4, 0.9)
	ring:Hide()
	local under = art:CreateTexture(nil, "ARTWORK", nil, -1) -- (the character slot's class icon)
	under:SetAllPoints()
	under:Hide()
	local icon = art:CreateTexture(nil, "ARTWORK")
	icon:SetAllPoints()
	if art.CreateMaskTexture then
		for _, texture in ipairs({ glow, ring, under, icon }) do
			local mask = art:CreateMaskTexture()
			mask:SetAllPoints(texture)
			mask:SetTexture(MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
			texture:AddMaskTexture(mask)
		end
	end
	slot.art, slot.glow, slot.ring, slot.under, slot.icon = art, glow, ring, under, icon
	slot:Hide()
	slots[i] = slot
end

-- The key's button: its binding clicks it on the way down and up. Its action
-- only ever runs on the way up, and only when the snippet picks a slot (as
-- the "button" slotN, whose clickbutton is that slot's game button).
keyButton = CreateFrame("Button", KEY_BUTTON, nil, "SecureActionButtonTemplate")
keyButton:RegisterForClicks("AnyDown", "AnyUp")
keyButton:SetAttribute("useOnKeyDown", false)
for i = 1, #BUTTONS do
	keyButton:SetAttribute("type-slot" .. i, "click")
end
keyButton:SetScript("PreClick", function(_, _, down)
	if down then
		if not wheel:IsShown() then
			Build() -- (out of a fight: freshly laid out)
			ns.CloseCameraWheel()
		end
	elseif wheel:IsShown() then
		ShowUIFor(SlotAtCursor())
	end
end)
_G["BINDING_NAME_CLICK " .. KEY_BUTTON .. ":LeftButton"] = L["Menu wheel (hold)"]
ns.OnLanguage(function()
	_G["BINDING_NAME_CLICK " .. KEY_BUTTON .. ":LeftButton"] = L["Menu wheel (hold)"]
end)

-- Down: up round the cursor (or, already up, away). Up: opens the slot the
-- cursor points at; let go in the middle, it stays up to click one.
wheel:WrapScript(keyButton, "OnClick", [[
	local area = owner:GetFrameRef("area")
	if down then
		if owner:IsShown() then
			owner:Hide()
			return false
		end
		-- (cineoff: its Wheels page switched off, MarkerWheel.lua's ApplyWheelSwitches.)
		if (owner:GetAttribute("count") or 0) == 0 or owner:GetAttribute("cineoff") then
			return false
		end
		-- (One wheel at a time: the marker wheels are put away. MarkerWheel.lua
		-- sets the refs.)
		for i = 1, owner:GetAttribute("others") or 0 do
			local other = owner:GetFrameRef("other" .. i)
			if other then
				other:Hide()
			end
		end
		owner:ClearAllPoints()
		owner:SetPoint("CENTER", "$cursor")
		area:EnableMouse(false)
		owner:Show()
		owner:SetBindingClick(true, "ESCAPE", "]] .. AREA .. [[", "Escape")
		held = true
		return false
	end
	if not held or not owner:IsShown() then
		return false
	end
	held = false
	local fx, fy = area:GetMousePosition()
	local al, ab, aw, ah = area:GetRect()
	local wl, wb, ww, wh = owner:GetRect()
	if not (fx and al and wl) then
		owner:Hide()
		return false
	end
	local dx = al + fx * aw - (wl + ww / 2)
	local dy = ab + fy * ah - (wb + wh / 2)
	local dead = owner:GetAttribute("deadzone")
	if dx * dx + dy * dy < dead * dead then
		area:EnableMouse(true)
		return false
	end
	if owner:GetAttribute("pad") then
		local place = math.floor((math.deg(math.atan2(dy, dx)) % 360 + 22.5) / 45) % 8 + 1
		local page = owner:GetAttribute("page")
		owner:Hide()
		return "p" .. page .. "s" .. place
	end
	local count = owner:GetAttribute("count")
	local step = 360 / count
	local angle = (90 - math.deg(math.atan2(dy, dx))) % 360
	local index = math.floor((angle + step / 2) / step) % count + 1
	owner:Hide()
	return "slot" .. index
]])
-- A click on the catcher: the slot the cursor points at, or (in the middle,
-- off the disc, or Escape) just away.
wheel:WrapScript(area, "OnClick", [[
	local fx, fy = self:GetMousePosition()
	local al, ab, aw, ah = self:GetRect()
	local wl, wb, ww, wh = owner:GetRect()
	owner:Hide()
	if button == "Escape" or not (fx and al and wl) then
		return false
	end
	local dx = al + fx * aw - (wl + ww / 2)
	local dy = ab + fy * ah - (wb + wh / 2)
	local dead, outer = owner:GetAttribute("deadzone"), owner:GetAttribute("outer")
	local far = dx * dx + dy * dy
	if far < dead * dead or far > outer * outer then
		return false
	end
	if owner:GetAttribute("pad") then
		local place = math.floor((math.deg(math.atan2(dy, dx)) % 360 + 22.5) / 45) % 8 + 1
		return "p" .. owner:GetAttribute("page") .. "s" .. place
	end
	local count = owner:GetAttribute("count")
	local step = 360 / count
	local angle = (90 - math.deg(math.atan2(dy, dx))) % 360
	return "slot" .. (math.floor((angle + step / 2) / step) % count + 1)
]])
wheel:SetAttribute("_onhide", [[
	self:ClearBindings()
	held = false
]])
-- The gamepad look's pages: while it's up, the mouse wheel turns them (with a
-- modifier held too, as the wheel's own key may have one).
pager = CreateFrame("Button", PAGER, nil, "SecureHandlerClickTemplate")
pager:RegisterForClicks("AnyDown", "AnyUp")
pager:SetFrameRef("wheel", wheel)
pager:SetAttribute("_onclick", [[
	-- (Once a notch, whether the game sends the press, the release or both.)
	if not down and pressed then
		pressed = false
		return
	end
	pressed = down
	local wheel = self:GetFrameRef("wheel")
	local turn = button == "next" and 1 or -1
	wheel:SetAttribute("page", (wheel:GetAttribute("page") - 1 + turn) % 3 + 1)
]])
wheel:SetAttribute("_onshow", [[
	if not self:GetAttribute("pad") then
		return
	end
	self:SetAttribute("page", 2)
	self:SetBindingClick(true, "MOUSEWHEELUP", "CinematicMenuWheelPager", "prev")
	self:SetBindingClick(true, "MOUSEWHEELDOWN", "CinematicMenuWheelPager", "next")
	self:SetBindingClick(true, "SHIFT-MOUSEWHEELUP", "CinematicMenuWheelPager", "prev")
	self:SetBindingClick(true, "SHIFT-MOUSEWHEELDOWN", "CinematicMenuWheelPager", "next")
	self:SetBindingClick(true, "CTRL-MOUSEWHEELUP", "CinematicMenuWheelPager", "prev")
	self:SetBindingClick(true, "CTRL-MOUSEWHEELDOWN", "CinematicMenuWheelPager", "next")
	self:SetBindingClick(true, "ALT-MOUSEWHEELUP", "CinematicMenuWheelPager", "prev")
	self:SetBindingClick(true, "ALT-MOUSEWHEELDOWN", "CinematicMenuWheelPager", "next")
]])

-- Our side: fades in, and shows what the cursor points at.
local sinceRefresh = 0
local function OnUpdate(_, elapsed)
	local alpha = wheel:GetAlpha()
	if alpha < 1 then
		wheel:SetAlpha(math.min(1, alpha + elapsed / FADE_TIME))
	end
	if isPad then
		local page = wheel:GetAttribute("page") or PAD_HOME
		if page ~= drawnPage then
			if drawnPage then
				PadSound("GAMEPAD_RADIAL_MENU_TAB_OVER")
			end
			PadDraw(page)
		end
	end
	Pick(SlotAtCursor(area:IsMouseEnabled()))
	sinceRefresh = sinceRefresh + elapsed
	if sinceRefresh >= 0.2 then
		sinceRefresh = 0
		Refresh() -- (a window closing, a button enabled...)
	elseif not isPad then
		UpdateText()
	end
end
wheel:HookScript("OnShow", function()
	wheel:SetAlpha(0)
	Pick(nil)
	drawnPage = nil
	if isPad then
		PadSound("GAMEPAD_RADIAL_MENU_OPEN")
		return
	end
	for i, item in ipairs(shown) do
		if item.entry.portrait then
			SetPortrait(slots[i]) -- (again, now it's on screen)
		end
	end
	Refresh()
end)
wheel:HookScript("OnHide", function()
	Pick(nil)
end)
ns.SetOnUpdate(wheel, ns.Profiled("Menu wheel", OnUpdate))

-- Laid out at login and again as a fight starts (just before the lockdown),
-- so the ring in a fight matches the bar.
local watcher = CreateFrame("Frame")
watcher:RegisterEvent("PLAYER_ENTERING_WORLD")
watcher:RegisterEvent("PLAYER_REGEN_DISABLED")
watcher:RegisterEvent("UI_SCALE_CHANGED")
watcher:SetScript("OnEvent", Build)
ns.BuildMenuWheel = Build -- (the master wheel's, before it opens this one)

-- For the Wheels page's preview: the buttons on the bar now, each with its
-- name and Paint(icon, under), which draws its art on those two textures as
-- the wheel does.
function ns.MenuWheelPreview()
	local list = {}
	if PadOn() then
		local pages = PadList()
		for p = 1, #PAD_PAGES do
			for i = 1, 8 do
				local item = pages[p][i]
				if item then
					list[#list + 1] = { label = item.title, Paint = function(icon, under)
						under:Hide()
						icon:SetAtlas(item.atlas or (PAD_ICON .. item.icon))
					end }
				end
			end
		end
		return list
	end
	for _, item in ipairs(BarButtons()) do
		local entry, button = item.entry, item.button
		list[#list + 1] = { label = ButtonLabel(button, entry), Paint = function(icon, under)
			SetIcon({ icon = icon, under = under }, entry, button)
		end }
	end
	return list
end
end) -- (ns.Module "qol")
