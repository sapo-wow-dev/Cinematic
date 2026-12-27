-- Themes 2.0, Honor's panels (the user, 2026-12-26: steel on the big panels, a thin red line on the small ones): the
-- game's own borders turned gray and tinted, where they are. Nothing is drawn, moved or resized, so they can't come out
-- of place; None gives each its own color back. Left alone: icons, fills, and whatever a color says something with
-- (an item's quality, a debuff's kind, rested, "can't interrupt", the color you gave a chat tab).
-- Not while a live theme is on (it colors the same art, Style/InterfaceRecolor.lua), nor action buttons another look has.
--
-- Cost: nothing until picked, then a color set once a texture (a few hundred). After: a window's or a bag's as it opens, the
-- lines of a bar when the game lays them out anew. No OnUpdate, no hook on a texture.
-- Where each is: the game's own code (Forever's export), listed in Tools/tests/themes2-page.md. Dev copy only.
local _, ns = ...

local STEEL, RED = { 1, 0.92, 0.98 }, { 0.95, 0.2, 0.22 }
local Panels = { STEEL = STEEL, RED = RED }
ns.ThemesTwoPanels = Panels

local wearing = false
local dyed = {} -- (texture -> its own { r, g, b, gray })

local function Plain(value) return value ~= nil and not (issecretvalue and issecretvalue(value)) end
local function Dye(texture, tint)
	if not (texture and texture.SetDesaturated and ns.Reachable(texture)) then return end
	local r, g, b, alpha = texture:GetVertexColor()
	if not dyed[texture] then
		dyed[texture] = Plain(r) and Plain(g) and Plain(b) and { r, g, b, texture:IsDesaturated() == true } or { 1, 1, 1, false }
	end
	texture:SetDesaturated(true)
	-- (A texture's alpha is the fourth of its color: kept.)
	texture:SetVertexColor(tint[1], tint[2], tint[3], Plain(alpha) and alpha or 1)
end
local function Undye()
	for texture, own in pairs(dyed) do
		local _, _, _, alpha = texture:GetVertexColor()
		texture:SetDesaturated(own[4])
		texture:SetVertexColor(own[1], own[2], own[3], Plain(alpha) and alpha or 1)
	end
	dyed = {}
end

local function Keys(frame, tint, ...)
	if type(frame) ~= "table" then return end
	for i = 1, select("#", ...) do Dye(frame[select(i, ...)], tint) end
end
local function Regions(frame, tint, but)
	for _, region in ipairs({ frame:GetRegions() }) do
		if region ~= but and region:GetObjectType() == "Texture" then Dye(region, tint) end
	end
end
local function Faces(button, tint) -- (a button's own art, up, held and off)
	if not button then return end
	for _, get in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetDisabledTexture" }) do
		if button[get] then Dye(button[get](button), tint) end
	end
end
local PIECES = { "TopLeftCorner", "TopRightCorner", "BottomLeftCorner", "BottomRightCorner", "TopEdge", "BottomEdge", "LeftEdge", "RightEdge" }
local function Nine(slice, tint)
	if type(slice) == "table" then for _, key in ipairs(PIECES) do Dye(slice[key], tint) end end
end

-- Hooked once, the first time it's worn.
local hooked = {}
local function Then(frame, method, again)
	if hooked[frame] or type(frame[method]) ~= "function" then return end
	hooked[frame] = true
	hooksecurefunc(frame, method, function() if wearing then again(frame) end end)
end
local function AsItOpens(frame, dress)
	if hooked[frame] then return end
	hooked[frame] = true
	-- (After the game has built what's in it.)
	local function Now() if wearing then dress(frame) end end
	frame:HookScript("OnShow", function() if wearing then C_Timer.After(0, Now) end end)
end
local function Dividers(frame)
	for _, key in ipairs({ "HorizontalDividersPool", "VerticalDividersPool" }) do
		if frame[key] then for divider in frame[key]:EnumerateActive() do Regions(divider, STEEL) end end
	end
end
local function WithDividers(frame)
	Dividers(frame)
	Then(frame, "UpdateDividers", Dividers)
end

local function Minimap()
	Dye(_G.MinimapCompassTexture, STEEL)
	Dye(_G.MinimapCompassTextureUnderlay, STEEL)
	-- (Not the calendar: its picture and frame are one texture, all gray it looks switched off, q8ab2.)
	Keys(_G.AddonCompartmentFrame, STEEL, "StateTexture")
	local cluster = _G.MinimapCluster
	if not cluster then return end
	Keys(cluster.ZoneTextButton, RED, "StateTexture")
	Keys(cluster, RED, "BorderTop") -- (retail's)
	if cluster.Tracking then
		Keys(cluster.Tracking, STEEL, "Background")
		Keys(cluster.Tracking.Button, STEEL, "StateTexture")
	end
	if cluster.DielFrame then Regions(cluster.DielFrame, STEEL, cluster.DielFrame.Background) end
end

-- Every action button but bar 1's (ThemesTwoHonor.lua): its frame red, as the rims on bar 1.
local BUTTONS = { MultiBarBottomLeftButton = 12, MultiBarBottomRightButton = 12, MultiBarRightButton = 12, MultiBarLeftButton = 12,
	MultiBar5Button = 12, MultiBar6Button = 12, MultiBar7Button = 12, StanceButton = 10, PetActionButton = 10, PossessButton = 2 }
Panels.BUTTONS = BUTTONS
local function Buttons()
	if ns.ThemesTwoHonor.ButtonsTaken() then return end
	for name, count in pairs(BUTTONS) do
		for i = 1, count do
			local button = _G[name .. i]
			if button then
				Dye(button:GetNormalTexture(), RED)
				Keys(button, STEEL, "SlotArt", "SlotBackground")
			end
		end
	end
	local pages = _G.MainActionBar and _G.MainActionBar.ActionBarPageNumber
	if pages then
		Faces(pages.UpButton, STEEL)
		Faces(pages.DownButton, STEEL)
	end
end

local function Bars()
	for _, name in ipairs({ "MainStatusTrackingBarContainer", "SecondaryStatusTrackingBarContainer" }) do
		local box = _G[name]
		if box then
			Keys(box, STEEL, "BarFrameTexture")
			WithDividers(box)
		end
	end
	for _, name in ipairs({ "PlayerCastingBarFrame", "OverlayPlayerCastingBarFrame", "PetCastingBarFrame", "TargetFrameSpellBar", "FocusFrameSpellBar" }) do
		Keys(_G[name], STEEL, "Border", "TextBorder")
	end
end

local function Menu()
	local micro, bags = _G.MicroMenu, _G.BagsBar
	if micro then
		Keys(micro, STEEL, "BorderArt")
		for _, button in ipairs({ micro:GetChildren() }) do Keys(button, STEEL, "Background", "PushedBackground") end
	end
	if bags then
		Keys(bags, STEEL, "BorderArt")
		WithDividers(bags)
	end
	for _, name in ipairs({ "MainMenuBarBackpackButton", "CharacterBag0Slot", "CharacterBag1Slot", "CharacterBag2Slot", "CharacterBag3Slot",
		"CharacterReagentBag0Slot", "KeyRingButton" }) do Faces(_G[name], STEEL) end
end

local function Bag(frame)
	Nine(frame.NineSlice, STEEL)
	if frame.MoneyFrame then Keys(frame.MoneyFrame.Border, STEEL, "Left", "Middle", "Right") end
	if frame.EnumerateItems then
		for _, item in frame:EnumerateItems() do if item.GetNormalTexture then Dye(item:GetNormalTexture(), RED) end end
	end
end
local function Bags()
	for i = 0, 13 do
		local frame = _G[i == 0 and "ContainerFrameCombinedBags" or "ContainerFrame" .. i]
		if frame then
			AsItOpens(frame, Bag)
			if frame:IsShown() then Bag(frame) end
		end
	end
end

-- The game's other windows: the frame round each. Many load when first opened.
local WINDOWS = { "CharacterFrame", "PlayerSpellsFrame", "WorldMapFrame", "FriendsFrame", "MerchantFrame", "GossipFrame", "QuestFrame",
	"MailFrame", "OpenMailFrame", "CollectionsJournal", "EncounterJournal", "PVEFrame", "GameMenuFrame", "LootFrame", "TradeFrame", "CommunitiesFrame",
	"ProfessionsFrame", "ProfessionsBookFrame", "AuctionHouseFrame", "BankFrame", "InspectFrame", "SettingsPanel", "MacroFrame", "DressUpFrame",
	"ClassTrainerFrame", "TaxiFrame", "TimeManagerFrame", "StaticPopup1", "StaticPopup2", "StaticPopup3", "StaticPopup4" }
local function Window(frame)
	Nine(frame.NineSlice, STEEL)
	for _, key in ipairs({ "Border", "BorderFrame", "BG" }) do
		local inner = frame[key]
		if type(inner) == "table" and inner.GetObjectType and inner:GetObjectType() ~= "Texture" then
			Nine(inner, STEEL)
			Nine(inner.NineSlice, STEEL)
		end
	end
end
local function Windows()
	for _, name in ipairs(WINDOWS) do
		local frame = _G[name]
		if type(frame) == "table" and frame.HookScript and ns.Reachable(frame) then
			AsItOpens(frame, Window)
			Window(frame)
		end
	end
end

local MODULES = { "QuestObjectiveTracker", "CampaignQuestObjectiveTracker", "AchievementObjectiveTracker", "AdventureObjectiveTracker",
	"BonusObjectiveTracker", "WorldQuestObjectiveTracker", "ScenarioObjectiveTracker", "ProfessionsRecipeTracker", "MonthlyActivitiesObjectiveTracker",
	"InitiativeTasksObjectiveTracker", "UIWidgetObjectiveTracker" }
local function Header(frame, tint)
	local header = frame and frame.Header
	if not header then return end
	Keys(header, tint, "Background")
	Faces(header.MinimizeButton, STEEL)
	Faces(header.FilterButton, STEEL)
end
local function Small()
	Header(_G.ObjectiveTrackerFrame, RED)
	for _, name in ipairs(MODULES) do Header(_G[name], STEEL) end
	for _, name in ipairs({ "GameTooltip", "ItemRefTooltip", "ShoppingTooltip1", "ShoppingTooltip2" }) do
		if _G[name] then Nine(_G[name].NineSlice, RED) end
	end
	for i = 1, 10 do
		Keys(_G["ChatFrame" .. i .. "Tab"], STEEL, "Left", "Middle", "Right")
		for _, side in ipairs({ "Left", "Mid", "Right" }) do Dye(_G["ChatFrame" .. i .. "EditBox" .. side], STEEL) end
	end
end

-- Why they're left alone, or nil.
function Panels.Taken()
	if ns.ThemeRing and ns.ThemeRing() then return "a style theme colors them" end
end

local late = CreateFrame("Frame")
late:SetScript("OnEvent", function() if wearing then Windows() end end)

-- (Out of fights only: ThemesTwoHonor.lua's BarLater.)
function Panels.Wear(on)
	on = on and not Panels.Taken() or false
	if on == wearing then return end
	wearing = on
	if not on then
		late:UnregisterAllEvents()
		return Undye()
	end
	late:RegisterEvent("ADDON_LOADED")
	for _, dress in ipairs({ Minimap, Buttons, Bars, Menu, Bags, Windows, Small }) do dress() end
end

-- What a test reads: worn, the textures colored now.
function Panels.State() return wearing, dyed end
