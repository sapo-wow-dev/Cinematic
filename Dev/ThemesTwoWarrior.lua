-- Themes 2.0, Warrior (the user's pick, 2026-12-26): your own player frame as an old war blade: your face in the guard's ring,
-- your name on the steel, health and power set into it. Only yours: target, pet and party stay the game's. The art is
-- our own, drawn whole by Media/make_warrior_art.py (not the game's art, not the game's shape).
--
-- The sword lies over the face and bars, with holes for them; what's behind is cut to the holes (one mask), so nothing
-- shows through it in a fade. The game's art, bars and texts are see-through while it's on, its icons stay; the click
-- area is the game's. A druid's third bar isn't on it yet.
-- Health and power are secret in the game's hands: Honor's own calls pass them straight into the bars, never read.
--
-- Cost: nothing until picked. Then your own unit events (a few a second in a fight), a call or two each, no table, no
-- OnUpdate. Off: every event let go.
-- Dev copy only (CinematicDev.toc, .pkgmeta) until the release it goes in.
local ADDON_NAME, ns = ...

local FONT = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Fonts\\Marcellus-Regular.ttf"
local CLAMP = "CLAMPTOBLACKADDITIVE"
-- (x, y down from the game's frame's top left, wide, high: make_warrior_art.py prints them.)
local SWORD = { -3.74, 8.1, 283.91, 83.01 }
local FACE, HEALTH_BOX, POWER_BOX = 28.39, { 85.28, 33.72, 125.11, 19.49 }, { 85.28, 55.14, 125.11, 9.62 }
local HEALTH, MANA, TONE = { 0.22, 0.64, 0.19 }, { 0.14, 0.33, 0.72 }, 0.64
local GOLD = { 1, 0.87, 0.45 }

local Warrior = {}
ns.ThemesTwoWarrior = Warrior
local Honor = ns.ThemesTwoHonor

local function Place(region, box)
	region:SetSize(box[3], box[4])
	region:SetPoint("TOPLEFT", box[1], -box[2])
end

-- The picture nearer its size on screen: the game draws a big one small by skipping pixels, and thin lines break up.
local function Fit(f)
	local name = Honor.Dots(f) * SWORD[3] > 600 and "WarriorSword" or "WarriorSwordSmall"
	if f.picture == name then return end
	f.picture = name
	f.sword:SetTexture(ns.TEXTURES .. name)
end

local function Cut(f, on, ...)
	local mask = on:CreateMaskTexture()
	mask:SetTexture(ns.TEXTURES .. "WarriorHoles", CLAMP, CLAMP)
	mask:SetAllPoints(f.sword)
	for i = 1, select("#", ...) do select(i, ...):AddMaskTexture(mask) end
end

local function Bar(f, box, color)
	local bar = CreateFrame("StatusBar", nil, f)
	bar:SetFrameLevel(f:GetFrameLevel()) -- (the sword's layer is over it)
	bar:EnableMouse(false)
	Place(bar, box)
	bar:SetStatusBarTexture(ns.TEXTURES .. "WarriorFill")
	bar:SetStatusBarColor(color[1], color[2], color[3])
	bar.tone, bar.mana = TONE, MANA
	local fill = bar:GetStatusBarTexture()
	fill:SetDrawLayer("ARTWORK", 0)
	-- (The dark only where it's empty, and the bright line at the fill's end: both hang on the fill.)
	bar.ground = bar:CreateTexture(nil, "ARTWORK", nil, 0)
	bar.ground:SetPoint("TOPLEFT", fill, "TOPRIGHT")
	bar.ground:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT")
	bar.ground:SetColorTexture(0.075, 0.075, 0.08)
	bar.tip = bar:CreateTexture(nil, "ARTWORK", nil, 1)
	bar.tip:SetWidth(1.2)
	bar.tip:SetPoint("TOPRIGHT", fill, "TOPRIGHT")
	bar.tip:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT")
	bar.tip:SetColorTexture(1, 1, 0.9, 0.4)
	Cut(f, bar, fill, bar.ground, bar.tip)
	return bar
end

-- (Numbers in the game's own font: Marcellus' 1 reads as an I, and its 3, 5 and 7 hang below the line. qd4fc.)
local function Text(f, font, size, point, x, y, color)
	local text = f:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall", 2)
	if size then text:SetFont(FONT, size, "") end
	text:SetPoint(point, f, "TOPLEFT", x, -y)
	text:SetTextColor(color[1], color[2], color[3])
	if size or color == GOLD then
		text:SetShadowColor(0, 0, 0, 1)
		text:SetShadowOffset(1, -1)
	end
	return text
end

function Warrior.Draw(on)
	local f = CreateFrame("Frame", nil, on)
	f.spec = {} -- (no bands, no sides: Honor's calls ask)
	f:SetAllPoints(on)
	f:SetFrameLevel(on:GetFrameLevel() + 1)
	f:EnableMouse(false)
	f.sword = f:CreateTexture(nil, "OVERLAY", nil, 0)
	f.sword:SetTexelSnappingBias(0)
	f.sword:SetSnapToPixelGrid(false)
	Place(f.sword, SWORD)
	Fit(f)
	f.face = f:CreateTexture(nil, "BACKGROUND", nil, 2)
	f.face:SetSize(2 * FACE + 1, 2 * FACE + 1)
	f.face:SetPoint("CENTER", f, "TOPLEFT", 54, -49)
	Cut(f, f, f.face)
	f.health = Bar(f, HEALTH_BOX, HEALTH)
	f.power = Bar(f, POWER_BOX, MANA)
	local middle, white = HEALTH_BOX[1] + HEALTH_BOX[3] / 2 + 1.5, { 1, 1, 1 }
	f.name = Text(f, nil, 11, "LEFT", 93.7, 27.6, GOLD)
	f.name:SetWidth(112)
	f.name:SetJustifyH("LEFT")
	f.name:SetWordWrap(false)
	f.healthText = Text(f, "TextStatusBarText", nil, "CENTER", middle, HEALTH_BOX[2] + HEALTH_BOX[4] / 2, white)
	f.powerText = Text(f, "TextStatusBarText", nil, "CENTER", middle, POWER_BOX[2] + POWER_BOX[4] / 2, white)
	f.level = Text(f, "GameFontNormalSmall", nil, "CENTER", 30.4, 73.8, GOLD)
	return f
end

-- The page's small one: numbers that never change, your face; the whole blade fits the tile.
function Warrior.Preview(on)
	local box = CreateFrame("Frame", nil, on)
	box:SetScale(0.91)
	box:SetSize(232, 100)
	box:SetPoint("TOPLEFT", -40, -8)
	box:EnableMouse(false)
	local f = Warrior.Draw(box)
	f.health:SetMinMaxValues(0, 1)
	f.health:SetValue(0.82)
	f.power:SetMinMaxValues(0, 1)
	f.power:SetValue(0.55)
	f.name:SetText((UnitName("player")))
	f.level:SetText(UnitLevel("player"))
	f.healthText:SetText("82%")
	return f
end

local own, wearing = nil, false
local function Refresh()
	if not (wearing and own.host:IsVisible()) then return end -- (shown again: OnShow brings it up to date)
	Fit(own.f)
	Honor.Refresh(own)
end
local function OnEvent(_, event, arg)
	if not (wearing and own.host:IsVisible()) then return end
	if event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" then
		if arg == (own.host.unit or "player") then Honor.Health(own) end
	elseif event == "UNIT_POWER_FREQUENT" or event == "UNIT_MAXPOWER" then
		if arg == (own.host.unit or "player") then Honor.Power(own) end
	elseif event == "PLAYER_LEVEL_UP" then Honor.Level(own, arg)
	elseif event == "CVAR_UPDATE" then
		if arg == "statusText" or arg == "statusTextDisplay" then Refresh() end
	else -- (a form, a vehicle, a new zone or screen size: the game's own frame first, then ours by it)
		Refresh()
		C_Timer.After(0, Refresh)
	end
end

function Warrior.Wear(on)
	on = on and true or false
	if on == wearing then return true end
	local host = _G.PlayerFrame
	if on and not own then
		-- (fixed is nil: the unit is the frame's own, the vehicle while driving one.)
		own = { key = "warrior", host = host, f = Warrior.Draw(host), events = CreateFrame("Frame") }
		own.events:SetScript("OnEvent", OnEvent)
		host:HookScript("OnShow", Refresh)
	end
	wearing = on
	own.f:SetShown(on)
	Honor.PARTS.player(host, on)
	if not on then
		own.events:UnregisterAllEvents()
		return true
	end
	for _, list in ipairs({ Honor.EVENTS, Honor.MORE.player, { "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED" } }) do
		for _, event in ipairs(list) do
			if event:find("^UNIT_") then own.events:RegisterUnitEvent(event, "player", "vehicle") else own.events:RegisterEvent(event) end
		end
	end
	Refresh()
	return true
end

-- What a test reads: the frame, whether it's worn, its record.
function Warrior.State() return own and own.f, wearing, own end
