-- Cinematic: Roll Vision, a window of the group's loot rolls (rollWindow, the
-- Vision hub's General page), so you needn't read them in chat. Each item
-- rolled on gets a card: its icon and name, a bar for the time left, and a
-- row for each player with what they picked (need, greed, transmog) and, once
-- the rolls are revealed, their number. The winner goes to the top, lit;
-- passes share one line. In a raid a card lists only the top few: clicking
-- it lists everyone (and every pass), clicking again goes back. The window opens as a roll starts and goes again a
-- while after the last one's done. /cine rolls shows the latest ones.
--
-- The rolls come from the game's loot history (C_LootHistory, what /loot
-- shows): the server tells the whole group everyone's choice and number.
-- Clients without it get nothing here (the options hide).
local ADDON_NAME, ns = ...
local CreateFrame, _, C_Timer = ns.TimedFile("Visions/RollWindow.lua")
-- (Whether this client can have it: as the files load, for the vision wheel's slots.)
local History = C_LootHistory
ns.hasRollWindow = History and History.GetSortedInfoForDrop and History.GetSortedDropsForEncounter and true or nil
ns.Module("visions", function() -- (the rest of this file: only with Visions loaded, Modules.lua)
local L = ns.L

if not ns.hasRollWindow then
	return
end

local WIDTH = 280
local ICON = 34
local ROW = 16
local MAX_CARDS = 8    -- newest first; older ones drop off the end (rollMaxPanels, up to this)
local PER_COLUMN = 4   -- ...this many down, the rest in a second column to the right
local MAX_PASSED = 4   -- names on the "Passed:" line; more (a raid), and it's only the count
local LINGER = 3       -- seconds a roll's panel stays once it's won (or all passed), the mouse off them

local State = Enum and Enum.EncounterLootDropRollState or {}
local NEED, NEED_OFF, TRANSMOG, GREED, NO_ROLL, PASS =
	State.NeedMainSpec or 0, State.NeedOffSpec or 1, State.Transmog or 2, State.Greed or 3,
	State.NoRoll or 4, State.Pass or 5
local ORDER = { [NEED] = 1, [NEED_OFF] = 2, [TRANSMOG] = 3, [GREED] = 4, [NO_ROLL] = 5, [PASS] = 6 }

local DICE = "Interface\\Buttons\\UI-GroupLoot-Dice-Up"
local COIN = "Interface\\Buttons\\UI-GroupLoot-Coin-Up"
local TRANSMOG_ATLAS = "lootroll-toast-icon-transmog-up"

local function Enabled()
	return ns.Setting("rollWindow")
end

-- Roll Vision on: the game's roll frames open in the top-left area
-- (QoL/CenterPanels.lua PlaceRolls, ns.ROLLS_SPOT), with Quality of Life left
-- out or Drag windows off too, so its panels (Popup location Right by
-- default) come up beside them there, not in the game's low-middle spot (the
-- user, 2026-12-11). Asked each time the game places them, not per frame.
function ns.RollsTopLeft()
	return Enabled() and true or false
end

-- Its look: the Style hub's Roll Vision page (rollStyle: on; off, these
-- defaults, whatever the page's set to). Colors as R, G, B keys.
local DEFAULTS = ns.DEFAULTS
DEFAULTS.rollStyle = true
-- The card itself: "classic" (part of the game's drop popup: its art behind the
-- card, the recessed boxes round the name and the rows, its timer bar, the
-- game's loot-roll icons; under the popup while you choose), or "plain" (the
-- card as it was: rollPanel, rollBarTexture...). Inside, pitted iron. Who had Cinematic before
-- Classic keeps plain (Migrations.lua). Tools/roll-vision-art-plan.md, Round 3.
DEFAULTS.rollLook = "classic"
DEFAULTS.rollPanel = "rounded"     -- cards on: "rounded" (the game's roll frame's edge), "flat" (a thin line), "none"
DEFAULTS.rollAlpha = 0.88          -- ...their background's opacity
DEFAULTS.rollDensity = "roomy"     -- player rows: "roomy" or "compact"
DEFAULTS.rollFont = "general"      -- the text's font (ns.QUEST_ITEM_FONTS' names; general: General's)
DEFAULTS.rollTextSize = 1          -- ...times its usual size
DEFAULTS.rollOutline = -1          -- ...outline: 0 none, 1 thin, 2 thick (-1: General's)
DEFAULTS.rollShadow = "general"    -- ...shadow: "game", "on" or "none" (ns.SetTextShadow; general: General's)
DEFAULTS.rollBarTexture = "general" -- the time left's bar: "flat" or a texture (ns.StyleTexturePath; general: General's)
DEFAULTS.rollBarColor = "quality"  -- ...its color: the item's "quality", "gold" or "custom" (rollBarR/G/B)
DEFAULTS.rollBarR, DEFAULTS.rollBarG, DEFAULTS.rollBarB = 1, 0.82, 0
DEFAULTS.rollBarHeight = 3
DEFAULTS.rollBarGround = 0.6      -- how dark it is behind the time left's bar, 0 to 1
DEFAULTS.rollPicks = "icons"       -- each pick as the game's "icons" (dice, coin) or "words" in their colors:
DEFAULTS.rollNeedR, DEFAULTS.rollNeedG, DEFAULTS.rollNeedB = 1, 0.7, 0.28
DEFAULTS.rollGreedR, DEFAULTS.rollGreedG, DEFAULTS.rollGreedB = 0.5, 0.83, 0.42
DEFAULTS.rollTransmogR, DEFAULTS.rollTransmogG, DEFAULTS.rollTransmogB = 0.5, 0.7, 1
DEFAULTS.rollNumbers = true        -- the numbers, once the rolls are revealed
DEFAULTS.rollWinner = "lit"        -- the winner's row: "lit" (and a crown), "crown" or "plain"
DEFAULTS.rollWinnerColor = "gold"  -- ...its light and number: "gold" or "custom" (rollWinnerR/G/B)
DEFAULTS.rollWinnerR, DEFAULTS.rollWinnerG, DEFAULTS.rollWinnerB = 1, 0.82, 0

local function Look()
	return ns.StyleLook("rollStyle")
end
local styleVersion = 1 -- (one more each time the look changes: cards and rows put in it again)
local dressedClassic -- (the style, Classic or not, they were last dressed in: FillCard)

-- The game's art Classic is made of, asked once: the loot history's atlases
-- (the popup's own sheet is on every client). Without them, plain.
local ATLASES = { "lootroll-icon-need", "lootroll-icon-greed", "lootroll-icon-transmog", "lootroll-icon-pass",
	"lootroll-icon-checkmark", "lootroll-pendingdot" }
local artInfo -- ([atlas] = its info; false: not on this client)
local function Art()
	if artInfo ~= nil then return artInfo end
	artInfo = false
	local Get = C_Texture and C_Texture.GetAtlasInfo
	if not Get then
		return artInfo
	end
	local found = {}
	for _, name in ipairs(ATLASES) do
		found[name] = Get(name)
		if not found[name] then return artInfo end
	end
	artInfo = found
	return artInfo
end
local forgetCast -- (the timer's art, asked about again: below)
function ns.RollArtForget() -- (Tools/offline/rolllooks.lua)
	artInfo = nil
	forgetCast()
end

-- Whether the cards are Classic now. (The page off goes by the defaults:
-- whoever had Cinematic before Classic keeps plain there too.)
local forced -- ("classic" or "plain": the Style tab's picture of each, drawn whatever's picked)
local function Classic(look)
	if forced then return forced == "classic" and Art() and true or false end
	if look.rollLook ~= "classic" or not Art() then return false end
	return not (ns.db and ns.db.rollLookOldDefault and not ns.StyleOn("rollStyle"))
end
ns.RollClassic = function() return Classic(Look()) end -- (the Style page: its plain-only rows)

-- The text's font: its own file unless the client's language needs the
-- game's (Cyrillic, Korean, Chinese names: boxes in the others).
local ROMAN = not ({ ruRU = true, koKR = true, zhCN = true, zhTW = true })[GetLocale and GetLocale() or ""]
local function StyleText(text, look)
	text.base = text.base or { text:GetFont() }
	local file, size, flags = text.base[1], text.base[2], text.base[3]
	if not (file and size) then
		return
	end
	if ROMAN then
		file = ns.StyleFontFile(look.rollFont) or file
	end
	ns.SetTextFont(text, file, size * look.rollTextSize, ns.OutlinedFlags(flags, look.rollOutline))
	ns.SetTextShadow(text, look.rollShadow)
end


-- Where the window comes up (rollPlace): "down" under the game's roll frames,
-- "right" or "left" beside them, or "separate", where last dropped.
local function RollPlace()
	local place = ns.Setting("rollPlace")
	return type(place) == "string" and place or "right"
end

local function Secret(value)
	return issecretvalue and issecretvalue(value)
end

-- "Name-Realm" -> "Name".
local function ShortName(name)
	if type(name) ~= "string" or Secret(name) then
		return name
	end
	return name:match("^[^%-]+") or name
end

local function ClassText(name, class)
	local color = type(class) == "string" and not Secret(class) and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
	name = ShortName(name) or "?"
	if color and color.colorStr and not Secret(name) then
		return "|c" .. color.colorStr .. name .. "|r"
	end
	return name
end

local function ItemIcon(link)
	local id = type(link) == "string" and not Secret(link) and tonumber(link:match("item:(%d+)"))
	if not id then
		return 134400 -- the question mark
	end
	local GetIcon = C_Item and C_Item.GetItemIconByID or GetItemIcon
	return GetIcon and GetIcon(id) or 134400
end

-- [Name] in its quality colour, without the brackets.
local function ItemText(link)
	if type(link) ~= "string" or Secret(link) then
		return link
	end
	return (link:gsub("|h%[(.-)%]|h", "|h%1|h"))
end

local function Done(info)
	return info.winner ~= nil or info.allPassed
end

-- The loot history's clock isn't documented: its "now" may count in seconds
-- or milliseconds. The first unfinished roll seen picks the one that puts it
-- inside its time; then that one's kept.
local CLOCKS = {
	function() return History.GetLootHistoryTime() end,
	function() return History.GetLootHistoryTime() * 1000 end,
	function() return History.GetLootHistoryTime() / 1000 end,
	function() return GetTime() end,
	function() return GetTime() * 1000 end,
	function() return time() end,
}
local clock -- the CLOCKS entry that fits, once found

local function Gone(now, info)
	return (now - info.startTime) / info.duration
end

-- The share of the roll's time gone, 0 to 1, or nil if it can't be told.
local function TimeGone(info)
	local start, duration = info.startTime, info.duration
	if type(start) ~= "number" or type(duration) ~= "number" or duration <= 0 or Secret(start) then
		return nil
	end
	if info.testClock then
		return math.min(math.max(Gone(GetTime(), info), 0), 1)
	end
	if not clock then
		for _, candidate in ipairs(CLOCKS) do
			local ok, now = pcall(candidate)
			if ok and type(now) == "number" then
				local gone = Gone(now, info)
				if gone >= -0.05 and gone <= 1.05 then
					clock = candidate
					break
				end
			end
		end
		if not clock then
			return nil
		end
	end
	local ok, now = pcall(clock)
	if not ok or type(now) ~= "number" then
		return nil
	end
	return math.min(math.max(Gone(now, info), 0), 1)
end

-- The item's quality (0 poor to 5 legendary...), from its link or the item
-- cache, or nil if it can't be told yet.
local TEST_QUALITY = {} -- [a made-up link] = its quality: the Roll Vision page preview's drops (a real link's never in it)
local function ItemQuality(link)
	if type(link) ~= "string" or Secret(link) then
		return nil
	end
	if TEST_QUALITY[link] then return TEST_QUALITY[link] end
	local quality = tonumber(link:match("|cnIQ(%d+):"))
	if quality then
		return quality
	end
	if C_Item and C_Item.GetItemQualityByID then
		local ok, value = pcall(C_Item.GetItemQualityByID, link)
		if ok and type(value) == "number" then
			return value
		end
	end
	local color = link:match("|c(%x%x%x%x%x%x%x%x)")
	for q, info in pairs(ITEM_QUALITY_COLORS or {}) do
		if color and info.hex and info.hex:lower():find(color:lower(), 1, true) then
			return q
		end
	end
end

-- (Roll Vision page's preview, while it asks the rules below: { Get = the
-- page's settings, raid = its tab's group }. Nil otherwise: ns.Setting and
-- your own group, as ever. MakeRollVisionPreview, at the end.)
local asking
local NONE = {} -- (an empty list, never written to)
local function Get(key)
	if asking then return asking.Get(key) end
	return ns.Setting(key)
end
local function InRaid()
	if asking then return asking.raid end
	return IsInRaid and IsInRaid() or false
end

local function Panels()
	return math.max(1, math.min(MAX_CARDS, Get("rollMaxPanels") or MAX_CARDS))
end

-- Its tooltip has a line in red (the armour or weapon type you can't wear,
-- another class's, a level you're not): you can't use it. Nil while the
-- game can't say (not loaded yet, or no tooltip data on this client).
local function Red(color)
	local r, g, b = color and color.r, color and color.g, color and color.b
	return type(r) == "number" and type(g) == "number" and type(b) == "number"
		and not (Secret(r) or Secret(g) or Secret(b)) and r > 0.99 and g < 0.2 and b < 0.2
end
local function Unusable(link)
	if type(link) ~= "string" or Secret(link) or link:find("|Hitem:0|h", 1, true)
		or not (C_TooltipInfo and C_TooltipInfo.GetHyperlink) then
		return nil
	end
	local ok, data = pcall(C_TooltipInfo.GetHyperlink, link)
	local lines = ok and type(data) == "table" and data.lines
	if type(lines) ~= "table" or #lines < 2 then
		return nil
	end
	for i = 2, #lines do -- (not the name)
		local line = lines[i]
		if type(line) == "table" and (Red(line.leftColor) or Red(line.rightColor)) then
			return true
		end
	end
	return false
end

-- One of the page's rules (rule: "Show", "Usable", "Best" or "Max") for an
-- item of this quality, from its group's grid (Raid in a raid, else Party:
-- a party or dungeon): Uncommon covers below it too, Legendary above it. An
-- item whose quality isn't known yet goes by Rare's.
local function QualityRow(quality)
	return (not quality or quality == 3) and "Rare" or quality <= 2 and "Uncommon"
		or quality == 4 and "Epic" or "Legendary"
end
local function RollGroup(raid)
	if raid == nil then raid = InRaid() end
	return raid and "Raid" or "Party"
end
local function QualitySetting(rule, quality, raid)
	return Get("roll" .. rule .. RollGroup(raid) .. QualityRow(quality))
end
local function QualityRule(rule, quality, raid)
	return QualitySetting(rule, quality, raid) and true or false
end

-- Player rows on an item's card: the top few (its group's and quality's Max),
-- the rest as "and N more".
local function MaxRows(drop)
	local raid = InRaid()
	return tonumber(QualitySetting("Max", ItemQuality(drop.info and drop.info.itemHyperlink), raid))
		or (raid and 3 or 5)
end

-- Its group's and quality's Show: "off" (no panel), "winner" (a panel once
-- it's won, just the winner) or "all" (every pick as it's made).
local function ShowMode(quality, raid)
	local mode = QualitySetting("Show", quality, raid)
	if mode == true then return "all" end -- (a tick, before it was a dropdown)
	return (mode == "winner" or mode == "all") and mode or "off"
end

-- You rolled Need on it (main or off spec), with rollAlwaysNeed on: every
-- pick shows, whatever its quality's grid says (Show, Usable).
local function YouNeed(info)
	if not Get("rollAlwaysNeed") then
		return false
	end
	for _, roll in ipairs(info.rollInfos or {}) do
		if roll.isSelf then
			return roll.state == NEED or roll.state == NEED_OFF
		end
	end
	return false
end

-- Its quality is shown at all (an item not known yet is).
local function QualityWanted(info)
	local quality = ItemQuality(info.itemHyperlink)
	return not quality or YouNeed(info) or ShowMode(quality) ~= "off"
end

-- Its quality shows just the winner, once it's won.
local function WinnerOnly(info)
	return not YouNeed(info) and ShowMode(ItemQuality(info.itemHyperlink)) == "winner"
end

-- Good enough for a panel (its quality's Show and Only items you can use
-- ticks); an item not known yet is. (testUnusable: the page preview's
-- made-up drop you can't use; a real one never has it.)
local function Wanted(info)
	if not QualityWanted(info) then
		return false
	end
	return YouNeed(info)
		or not (QualityRule("Usable", ItemQuality(info.itemHyperlink))
			and (info.testUnusable or Unusable(info.itemHyperlink)))
end

-- The item's quality colour, from its link (either way links colour it), else white.
local function QualityColor(link)
	if type(link) ~= "string" or Secret(link) then
		return 1, 1, 1
	end
	local quality = tonumber(link:match("|cnIQ(%d+):"))
	if quality then
		local color = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
		if color then
			return color.r, color.g, color.b
		end
	end
	local r, g, b = link:match("|c%x%x(%x%x)(%x%x)(%x%x)")
	if r then
		return tonumber(r, 16) / 255, tonumber(g, 16) / 255, tonumber(b, 16) / 255
	end
	return 1, 1, 1
end

-- A left-to-right fade of one colour. (Its two colours made once and set
-- again each time: each CreateColor is a table of the mixin's methods.)
local gradientFrom, gradientTo
local function Gradient(texture, r, g, b, fromAlpha, toAlpha)
	texture:SetColorTexture(1, 1, 1, 1)
	if texture.SetGradient and CreateColor then
		-- (A colour without SetRGBA, the Menu Lab's stand-in: made new each time, as before.)
		if not (gradientFrom and gradientFrom.SetRGBA) then
			gradientFrom, gradientTo = CreateColor(r, g, b, fromAlpha), CreateColor(r, g, b, toAlpha)
		end
		if gradientFrom.SetRGBA then
			gradientFrom:SetRGBA(r, g, b, fromAlpha)
			gradientTo:SetRGBA(r, g, b, toAlpha)
		end
		texture:SetGradient("HORIZONTAL", gradientFrom, gradientTo)
	elseif texture.SetGradientAlpha then
		texture:SetGradientAlpha("HORIZONTAL", r, g, b, fromAlpha, r, g, b, toAlpha)
	else
		texture:SetColorTexture(r, g, b, (fromAlpha + toAlpha) / 2)
	end
end

local function FadeIn(frame, seconds)
	local fade = frame:CreateAnimationGroup()
	local alpha = fade:CreateAnimation("Alpha")
	alpha:SetFromAlpha(0)
	alpha:SetToAlpha(1)
	alpha:SetDuration(seconds)
	alpha:SetSmoothing("OUT")
	return fade
end

---------------------------------------------------------------------------
-- The window: dark and flat, a thin gold rule under the title; each item a
-- card washed in its quality colour, a stripe of it down the left.

local CARD_W = WIDTH
local GAP = 8                        -- between the roll panels
local INSET = 8                      -- inside a card
local HEAD = ICON + 2 * INSET        -- a card's icon row
local GOLD = { 1, 0.82, 0 }
local CROWN = "Interface\\GroupFrame\\UI-Group-LeaderIcon"
-- The game hands over every number at once (when all have picked, or time's
-- up): they're revealed one by one, lowest first, the winner last.
local REVEAL_GAP = 0.35
-- Classic: the game's drop popup (GroupLootFrame.xml): its width, how far rows
-- sit in, its icon's corner, the gap under it, and the quality borders round
-- the item's icon.
local CLASSIC_X = 10
-- (One table for all of it, and its functions: the file is near Lua's limit of
-- 200 locals.) Pieces of the popup's sheet (LootToast, 1024 x 256) in its pixels.
local LOOT = {
	W = 277, ICON_X = 9, ICON_Y = 10, GAP = 3,
	BAR = "Interface\\PaperDollInfoFrame\\UI-Character-Skills-Bar",
	SHEET = "Interface\\LootFrame\\LootToast",
	BORDER = { 1, 112, 287, 188 },
	-- (The card's inside: the bank's pitted iron, solid, darkened; the recessed
	-- boxes thinned so it shows through them. The popup's own inside, under
	-- those boxes, was two see-through layers: black boxes on a clear card.)
	IRON = "Interface\\BankFrame\\Bank-Background", SHADE = 0.6, BOX_ALPHA = 0.65,
	NAMEBOX = { 342, 89, 482, 127 }, -- (the recessed box behind its item's name)
}
local QUALITY_BORDER = { [0] = "white", "white", "green", "blue", "purple", "orange", "artifact", "heirloom" }

local window
local DismissCard, DragStack, RemoveDrop, FindDrop, Layout -- (below: they need the window's insides)
local cards = {}    -- the card frames, reused
local shown = {}    -- the drops on show, newest first: { key, encounterID, lootListID, info }
local pinned = false -- opened with /cine rolls: stays until closed
local held -- Roll Vision's page: "try" (sample drops round and round) or "move" (still, to drag)
local EndHeld, MoveBar -- (below)
local testing        -- the test's fake drops, while it runs
local dismissed = {} -- drops whose window was closed by hand mid-roll: not brought back for them
local waiting = {} -- drops of a Winner quality seen while rolling: a panel once they're won
local RollPicks -- (Picks, below: a drop's picks as one log line)

local CLASSIC_ICON = { [NEED] = "lootroll-icon-need", [NEED_OFF] = "lootroll-icon-need",
	[GREED] = "lootroll-icon-greed", [TRANSMOG] = "lootroll-icon-transmog", [PASS] = "lootroll-icon-pass" }
-- (Only as it changes: Layout runs ten times a second while a roll's on.)
local function SetStateIcon(texture, state, classic, size)
	if texture.state == state and texture.classic == classic and texture.size == size then return end
	texture.state, texture.classic, texture.size = state, classic, size
	local atlas = classic and CLASSIC_ICON[state]
	texture:SetSize(size, size)
	texture:SetDesaturated(false)
	texture:SetVertexColor(1, 1, 1)
	if atlas then
		local info = artInfo[atlas]
		texture:SetAtlas(atlas)
		-- (The art isn't square: its own shape, as wide as the row's icon.)
		texture:SetSize(size, size * (info.height or 1) / (info.width or 1))
		if state == NEED_OFF then texture:SetVertexColor(0.65, 0.75, 1) end
		return
	end
	texture:SetTexCoord(0, 1, 0, 1) -- (an atlas's left on it)
	if state == TRANSMOG and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(TRANSMOG_ATLAS) then
		texture:SetAtlas(TRANSMOG_ATLAS)
	elseif state == NEED or state == NEED_OFF then
		texture:SetTexture(DICE)
		if state == NEED_OFF then
			texture:SetVertexColor(0.65, 0.75, 1) -- (off spec: a cooler dice)
		end
	elseif state == GREED or state == TRANSMOG then
		texture:SetTexture(COIN)
	else
		texture:SetTexture(nil)
	end
end

local function StateName(state)
	if state == NEED then return L["Need"]
	elseif state == NEED_OFF then return L["Need (off spec)"]
	elseif state == TRANSMOG then return L["Transmog"]
	elseif state == GREED then return L["Greed"]
	elseif state == PASS then return L["Pass"]
	end
	return L["Choosing..."]
end

local function SortRolls(a, b)
	if (a.isWinner and true or false) ~= (b.isWinner and true or false) then
		return a.isWinner and true or false
	end
	local ra, rb = type(a.roll) == "number" and a.roll or -1, type(b.roll) == "number" and b.roll or -1
	if ra ~= rb then
		return ra > rb
	end
	local oa, ob = ORDER[a.state] or 9, ORDER[b.state] or 9
	if oa ~= ob then
		return oa < ob
	end
	return tostring(ShortName(a.playerName)) < tostring(ShortName(b.playerName))
end

-- A one-pixel line.
local function Line(parent, layer, r, g, b, a)
	local line = parent:CreateTexture(nil, layer)
	line:SetColorTexture(r, g, b, a)
	return line
end

-- How far in from a panel's edge its rounded border reaches.
local RIM = 4
local EDGE = 22

-- Near-black behind a frame, in the game's rounded roll-frame border (tinted
-- by quality, as its roll frames are, with a dark line round the outside);
-- returns the border, for its colour. Its look (rounded, flat or none) is
-- StylePanel's; a colour for its border goes through BorderColor.
local function Panel(frame)
	local bg = frame:CreateTexture(nil, "BACKGROUND", nil, -3)
	bg:SetPoint("TOPLEFT", RIM, -RIM)
	bg:SetPoint("BOTTOMRIGHT", -RIM, RIM)
	bg:SetColorTexture(0.03, 0.03, 0.04, 0.88)
	local function Edge(outset, file, size)
		local edge = CreateFrame("Frame", nil, frame, BackdropTemplateMixin and "BackdropTemplate")
		edge:SetPoint("TOPLEFT", -outset, outset)
		edge:SetPoint("BOTTOMRIGHT", outset, -outset)
		edge:SetFrameLevel(frame:GetFrameLevel())
		edge:SetBackdrop({ edgeFile = file or "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = size or EDGE })
		return edge
	end
	local outer = Edge(2)
	outer:SetBackdropBorderColor(0, 0, 0, 0.9)
	local border = Edge(0)
	border:SetBackdropBorderColor(0.5, 0.5, 0.5, 0.8)
	-- (Flat: a one-pixel line round the background.)
	local flat = Edge(-RIM, "Interface\\Buttons\\WHITE8X8", 1)
	flat:Hide()
	frame.bg, frame.outer, frame.flat, frame.border = bg, outer, flat, border
	return border
end

do
local function Piece(owner, layer, sub, l, t, r, b)
	local texture = owner:CreateTexture(nil, layer, nil, sub)
	texture:SetTexture(LOOT.SHEET)
	texture:SetTexCoord(l / 1024, r / 1024, t / 256, b / 256)
	return texture
end

-- A piece of the sheet over anchor in nine parts, so its corners and edges keep
-- their shape at any size: owner's textures, added to list. The anchors resize
-- them; nothing to set again.
local function Sliced(list, owner, anchor, layer, sub, src, corner)
	local xs = { src[1], src[1] + corner, src[3] - corner, src[3] }
	local ys = { src[2], src[2] + corner, src[4] - corner, src[4] }
	local part = {}
	for row = 1, 3 do
		for col = 1, 3 do
			local texture = Piece(owner, layer, sub, xs[col], ys[row], xs[col + 1], ys[row + 1])
			part[(row - 1) * 3 + col] = texture
			list[#list + 1] = texture
		end
	end
	for _, at in ipairs({ { 1, "TOPLEFT" }, { 3, "TOPRIGHT" }, { 7, "BOTTOMLEFT" }, { 9, "BOTTOMRIGHT" } }) do
		part[at[1]]:SetSize(corner, corner)
		part[at[1]]:SetPoint(at[2], anchor, at[2])
	end
	local function Between(i, a, aPoint, b, bPoint)
		part[i]:SetPoint("TOPLEFT", part[a], aPoint)
		part[i]:SetPoint("BOTTOMRIGHT", part[b], bPoint)
	end
	Between(2, 1, "TOPRIGHT", 3, "BOTTOMLEFT")
	Between(8, 7, "TOPRIGHT", 9, "BOTTOMLEFT")
	Between(4, 1, "BOTTOMLEFT", 7, "TOPRIGHT")
	Between(6, 3, "BOTTOMLEFT", 9, "TOPRIGHT")
	Between(5, 1, "BOTTOMRIGHT", 9, "TOPLEFT")
end

function LOOT.Show(list, on)
	for _, texture in ipairs(list) do texture:SetShown(on) end
end

-- Iron in the popup's grey border behind frame. Textures made once.
function LOOT.Art(frame)
	if frame.loot then
		LOOT.Show(frame.loot, true)
		return
	end
	local list = {}
	local body = frame:CreateTexture(nil, "BACKGROUND", nil, -3)
	body:SetTexture(LOOT.IRON, "REPEAT", "REPEAT")
	body:SetHorizTile(true)
	body:SetVertTile(true)
	body:SetVertexColor(LOOT.SHADE, LOOT.SHADE, LOOT.SHADE)
	body:SetAllPoints()
	list[1] = body
	local edge = CreateFrame("Frame", nil, frame)
	edge:SetPoint("TOPLEFT", -4.5, 4.5)
	edge:SetPoint("BOTTOMRIGHT", 4.5, -4.5)
	Sliced(list, frame, edge, "BORDER", -1, LOOT.BORDER, 12)
	frame.loot = list
end

-- A recessed box of the popup's on card, sized by the anchor it returns.
function LOOT.Box(card)
	local anchor = CreateFrame("Frame", nil, card)
	anchor.pieces = {}
	Sliced(anchor.pieces, card, anchor, "BORDER", 0, LOOT.NAMEBOX, 7)
	for _, texture in ipairs(anchor.pieces) do texture:SetAlpha(LOOT.BOX_ALPHA) end
	return anchor
end
end

-- A panel's look: its background's opacity, the rounded edge or a flat line, or neither;
-- Classic: the drop popup's art in their place.
local function StylePanel(frame, look)
	if Classic(look) then
		frame.bg:Hide()
		frame.outer:Hide()
		frame.border:Hide()
		frame.flat:Hide()
		ns.HideThemeSlice(frame)
		if frame.themeOrnament then frame.themeOrnament:Hide() end
		LOOT.Art(frame)
		return
	end
	if frame.loot then LOOT.Show(frame.loot, false) end
	if frame.themeOrnament then frame.themeOrnament:Show() end
	local panel = look.rollPanel
	frame.bg:SetShown(panel ~= "none")
	local back, edge = ns.ThemePanel() -- (the style theme's panel)
	back = back or { 0.03, 0.03, 0.04 }
	frame.bg:SetColorTexture(back[1], back[2], back[3], look.rollAlpha)
	if panel ~= "none" then ns.ThemeOrnament(frame) end
	-- (A shaped panel in place of the rectangle and its edges.)
	frame.themeSliceOut = 2 -- (the item's icon sits close to the cut corner)
	local shaped = edge and panel ~= "none" and ns.DressThemeSlice(frame, back[1], back[2], back[3], look.rollAlpha,
		edge[1], edge[2], edge[3], 1)
	if not shaped then ns.HideThemeSlice(frame) end
	if shaped then frame.bg:Hide() end
	frame.outer:SetShown(panel == "rounded" and not shaped)
	frame.border:SetShown(panel == "rounded" and not shaped)
	frame.flat:SetShown(panel == "flat" and not shaped)
end

local function BorderColor(card, r, g, b, a)
	card.border:SetBackdropBorderColor(r, g, b, a)
	card.flat:SetBackdropBorderColor(r, g, b, a)
end

-- A small grey x in the top right corner, lighter on hover.
local function CloseButton(parent, onClick)
	local close = CreateFrame("Button", nil, parent)
	close:SetSize(24, 24)
	close:SetPoint("TOPRIGHT", -5, -5)
	for _, angle in ipairs({ 45, -45 }) do
		local bar = Line(close, "ARTWORK", 0.6, 0.6, 0.6, 1)
		bar:SetSize(18, 2)
		bar:SetPoint("CENTER")
		bar:SetRotation(math.rad(angle))
		close[#close + 1] = bar
	end
	close:SetScript("OnEnter", function(self)
		for _, bar in ipairs(self) do bar:SetColorTexture(1, 1, 1, 1) end
	end)
	close:SetScript("OnLeave", function(self)
		for _, bar in ipairs(self) do bar:SetColorTexture(0.6, 0.6, 0.6, 1) end
	end)
	close:SetScript("OnClick", onClick)
	return close
end

-- The x in the look: our grey lines, or Classic's red close button.
function LOOT.Close(close, classic)
	for _, bar in ipairs(close) do bar:SetShown(not classic) end
	if classic and not close.red then
		close.red = close:CreateTexture(nil, "ARTWORK")
		close.red:SetSize(20, 20)
		close.red:SetPoint("CENTER")
		close.glow = close:CreateTexture(nil, "HIGHLIGHT")
		close.glow:SetAllPoints(close.red)
		close.glow:SetBlendMode("ADD")
		if C_Texture.GetAtlasInfo("RedButton-Exit") then
			close.red:SetAtlas("RedButton-Exit")
			close.glow:SetAtlas("RedButton-Highlight")
		else
			close.red:SetTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Up")
			close.red:SetSize(28, 28)
			close.glow:SetTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Highlight")
		end
	end
	if close.red then
		close.red:SetShown(classic)
		close.glow:SetShown(classic)
	end
end

-- Beside the top panel's x: Detach (its own window, dragged anywhere:
-- Popup location Separate) or Dock (back by the game's roll frames, the
-- Popup location from before). The Style preview's dock / undock line icons (Textures/
-- PreviewIcons, cells 2 and 7), grey like the x, white on hover. The user,
-- 2026-12-11. Made once per panel; does nothing till clicked.
local ICONS = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Textures\\PreviewIcons"
local function DockIcon(texture, docked)
	local cell = docked and 7 or 2 -- (docked: shows "undock"; detached: "dock")
	local col, row = cell % 4, math.floor(cell / 4)
	texture:SetTexCoord(col / 4, (col + 1) / 4, row / 2, (row + 1) / 2)
end
local function DockTip(docked)
	return docked and L["Detach: drag the window anywhere."] or L["Dock: back beside the game's roll frames."]
end
local function DockButton(card, close)
	local dock = CreateFrame("Button", nil, card)
	dock:SetSize(22, 22)
	dock:SetPoint("RIGHT", close, "LEFT", -1, 0)
	dock.glyph = dock:CreateTexture(nil, "ARTWORK")
	dock.glyph:SetSize(16, 16)
	dock.glyph:SetPoint("CENTER")
	dock.glyph:SetTexture(ICONS)
	dock.glyph:SetVertexColor(0.6, 0.6, 0.6, 1)
	dock:SetScript("OnEnter", function(self)
		self.glyph:SetVertexColor(1, 1, 1, 1)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(DockTip(self.docked), 1, 1, 1, 1, true)
		GameTooltip:Show()
	end)
	dock:SetScript("OnLeave", function(self)
		self.glyph:SetVertexColor(0.6, 0.6, 0.6, 1)
		GameTooltip:Hide()
	end)
	dock:SetScript("OnClick", function() if ns.RollDockToggle then ns.RollDockToggle() end end)
	dock:Hide()
	return dock
end

local function NewRow(card)
	local row = CreateFrame("Frame", nil, card)
	row:SetSize(CARD_W - 2 * INSET + 4, ROW)
	row.lit = row:CreateTexture(nil, "BACKGROUND", nil, 2)
	row.lit:SetAllPoints()
	Gradient(row.lit, GOLD[1], GOLD[2], GOLD[3], 0.3, 0)
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(14, 14)
	row.icon:SetPoint("LEFT", 4, 0)
	row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	row.name:SetPoint("LEFT", row.icon, "RIGHT", 7, 0)
	row.name:SetJustifyH("LEFT")
	row.name:SetWordWrap(false)
	row.roll = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	row.roll:SetPoint("RIGHT", -4, 0)
	row.roll:SetJustifyH("RIGHT")
	-- A number arriving pops in: from big and faint to its size.
	row.pop = row.roll:CreateAnimationGroup()
	local grow = row.pop:CreateAnimation("Scale")
	if grow.SetScaleFrom then
		grow:SetScaleFrom(1.8, 1.8)
		grow:SetScaleTo(1, 1)
	else
		grow:SetFromScale(1.8, 1.8)
		grow:SetToScale(1, 1)
	end
	grow:SetOrigin("RIGHT", 0, 0)
	grow:SetDuration(0.25)
	grow:SetSmoothing("OUT")
	local appear = row.pop:CreateAnimation("Alpha")
	appear:SetFromAlpha(0)
	appear:SetToAlpha(1)
	appear:SetDuration(0.2)
	row.crown = row:CreateTexture(nil, "ARTWORK")
	row.crown:SetTexture(CROWN)
	row.crown:SetSize(12, 12)
	row.crown:SetPoint("RIGHT", row.roll, "LEFT", -4, 1)
	-- (Picks as words: in place of the icon, right of the name.)
	row.pick = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	row.pick:SetPoint("RIGHT", row.crown, "LEFT", -4, -1)
	row.pick:SetJustifyH("RIGHT")
	return row
end

-- How tall a player's row is.
local function RowHeight(look)
	return look.rollDensity == "compact" and 13 or ROW
end

-- A row in the look: its height, text, and the pick as an icon or a word.
local function StyleRow(row, look)
	row.styled = styleVersion
	local classic = Classic(look)
	row:SetWidth(classic and CARD_W - 2 * CLASSIC_X or CARD_W - 2 * INSET + 4)
	if classic then
		row.crown:SetAtlas("lootroll-icon-checkmark")
	else
		row.crown:SetTexCoord(0, 1, 0, 1)
		row.crown:SetTexture(CROWN)
	end
	if row.dots then
		for _, dot in ipairs(row.dots) do dot:Hide() end
	end
	local height = RowHeight(look)
	row:SetHeight(height)
	row.icon:SetSize(height - 2, height - 2)
	row.icon.state = nil -- (its atlas's shape set again)
	for _, text in ipairs({ row.name, row.roll, row.pick }) do StyleText(text, look) end
	local words = look.rollPicks == "words"
	row.icon:SetShown(not words)
	row.pick:SetShown(words)
	row.name:ClearAllPoints()
	if words then
		row.name:SetPoint("LEFT", 4, 0)
		row.name:SetPoint("RIGHT", row.pick, "LEFT", -6, 0)
	else
		row.name:SetPoint("LEFT", row.icon, "RIGHT", 7, 0)
		row.name:SetPoint("RIGHT", row.crown, "LEFT", -4, -1)
	end
	local r, g, b = unpack(GOLD)
	if look.rollWinnerColor == "custom" then
		r, g, b = look.rollWinnerR, look.rollWinnerG, look.rollWinnerB
	end
	row.winnerColor = { r, g, b }
	Gradient(row.lit, r, g, b, 0.3, 0)
end

-- A pick as a word, in its color (nothing while still choosing).
local function SetPickWord(text, state, look)
	local color = (state == NEED or state == NEED_OFF) and "rollNeed" or state == GREED and "rollGreed"
		or state == TRANSMOG and "rollTransmog"
	if not color then
		text:SetText("")
		return
	end
	text:SetText(StateName(state))
	text:SetTextColor(look[color .. "R"], look[color .. "G"], look[color .. "B"])
end

-- (parent: a preview's, the Style hub's Roll Vision page: not one of the
-- window's cards, nor dragged)
local function NewCard(index, parent)
	local card = CreateFrame("Button", nil, parent or window)
	card:SetWidth(CARD_W)
	-- (Room under it for Classic's parchment and tray.)
	card:SetFrameLevel(((parent or window):GetFrameLevel() or 1) + 3)
	card.border = Panel(card) -- (coloured as its item's quality, as the game's roll frames are)
	card.wash = card:CreateTexture(nil, "BACKGROUND", nil, -1)
	card.wash:SetPoint("TOPLEFT", RIM, -RIM)
	card.wash:SetPoint("BOTTOMLEFT", RIM, RIM)
	card.wash:SetWidth(CARD_W * 0.75)
	-- The icon in a thin frame of its quality colour.
	card.frame = card:CreateTexture(nil, "BORDER")
	card.frame:SetSize(ICON + 2, ICON + 2)
	card.frame:SetPoint("TOPLEFT", INSET + 1, -INSET + 1)
	card.icon = card:CreateTexture(nil, "ARTWORK")
	card.icon:SetSize(ICON, ICON)
	card.icon:SetPoint("CENTER", card.frame)
	card.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	card.item = card:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	card.item:SetPoint("TOPLEFT", card.frame, "TOPRIGHT", 9, -3)
	card.item:SetPoint("RIGHT", card, "RIGHT", -(INSET + 20), 0)
	card.item:SetJustifyH("LEFT")
	card.item:SetWordWrap(false)
	-- (compact, under the game's roll frame: just the name, small, to tell which one it is)
	card.itemSmall = card:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	card.itemSmall:SetPoint("TOPLEFT", INSET + 2, -INSET)
	card.itemSmall:SetPoint("RIGHT", card, "RIGHT", -(INSET + 20), 0)
	card.itemSmall:SetJustifyH("LEFT")
	card.itemSmall:SetWordWrap(false)
	card.status = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	card.status:SetPoint("TOPLEFT", card.item, "BOTTOMLEFT", 0, -5)
	card.status:SetPoint("RIGHT", card, "RIGHT", -INSET, 0)
	card.status:SetJustifyH("LEFT")
	card.status:SetWordWrap(false)
	card.status:SetTextColor(0.78, 0.78, 0.78)
	-- The time left: a bar across the card under the icon row, draining.
	card.track = card:CreateTexture(nil, "BORDER")
	card.track:SetColorTexture(0, 0, 0, 0.6)
	card.track:SetHeight(5)
	card.track:SetPoint("TOPLEFT", INSET, -(HEAD - 3))
	card.track:SetPoint("TOPRIGHT", -INSET, -(HEAD - 3))
	card.bar = card:CreateTexture(nil, "ARTWORK")
	card.bar:SetHeight(3)
	card.bar:SetPoint("LEFT", card.track, "LEFT", 1, 0)
	card.passed = card:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	card.passed:SetJustifyH("LEFT")
	card.passed:SetWidth(CARD_W - 2 * INSET)
	card.fade = FadeIn(card, 0.3)
	-- Fading away once its roll's over; then it's gone.
	card.fadeOut = card:CreateAnimationGroup()
	local out = card.fadeOut:CreateAnimation("Alpha")
	out:SetFromAlpha(1)
	out:SetToAlpha(0)
	out:SetDuration(0.8)
	out:SetSmoothing("IN")
	card.fadeOut:SetScript("OnFinished", function(self)
		local key = card.key
		self:GetParent():SetAlpha(0) -- (until Layout gives it the next one, faded in)
		RemoveDrop(key)
	end)
	-- Its own x: don't care about this one, away it goes. Dragging any moves them all.
	local close = CloseButton(card, function() DismissCard(card) end)
	if not parent then
		DragStack(card)
		card.dock = DockButton(card, close) -- (shown on the top panel only: Layout)
	end
	card.close = close
	card.rows = {}
	-- Hovering the icon shows the item; shift-click links it, as the game's item buttons do.
	card.hover = CreateFrame("Button", nil, card)
	card.hover:SetAllPoints(card.frame)
	card.hover:SetScript("OnEnter", function(self)
		if card.link and not card.link:find("|Hitem:0|h", 1, true) then -- (not the test's stand-ins)
			GameTooltip:SetOwner(self, "ANCHOR_LEFT")
			GameTooltip:SetHyperlink(card.link)
			GameTooltip:Show()
		end
	end)
	card.hover:SetScript("OnLeave", function() GameTooltip:Hide() end)
	card.hover:SetScript("OnClick", function() card:GetScript("OnClick")(card) end)
	if not parent then DragStack(card.hover) end
	-- A plain click lists everyone on it, or back to the top few.
	card:SetScript("OnClick", function(self)
		if IsShiftKeyDown() or IsControlKeyDown() then -- (linking it, trying it on)
			if self.link and HandleModifiedItemClick and not self.link:find("|Hitem:0|h", 1, true) then
				HandleModifiedItemClick(self.link)
			end
			return
		end
		local _, drop = FindDrop(self.key)
		if drop and (drop.expanded or self.cut) then
			drop.expanded = not drop.expanded
			Layout()
		end
	end)
	if not parent then cards[index] = card end
	return card
end


-- Where the item's name stops, short of the x (and the dock button); Classic's
-- name box with it.
function LOOT.NameRight(card, inset)
	card.item:SetPoint("RIGHT", card, "RIGHT", inset, 0)
	card.itemSmall:SetPoint("RIGHT", card, "RIGHT", inset, 0)
	if card.nameBox then
		card.nameBox:SetPoint("TOPRIGHT", card, "TOPRIGHT", inset + 6, -10)
	end
end

forgetCast = function() LOOT.cast = nil end

-- Classic's timer: the game's cast bar (background, gold fill, frame, spark),
-- red for the last quarter, as Emote Vision's. Its atlases asked about once; a
-- client without one keeps the popup's bar (false).
function LOOT.CastArt()
	if LOOT.cast == nil then
		local info = C_Texture and C_Texture.GetAtlasInfo
		local fill = info and info("ui-castingbar-filling-standard")
		local red = info and info("ui-castingbar-interrupted")
		local pip = info and info("ui-castingbar-pip")
		LOOT.cast = fill and red and pip and fill.leftTexCoord and info("ui-castingbar-background")
			and info("ui-castingbar-frame") and { fill = fill, red = red, pip = pip } or false
	end
	return LOOT.cast
end

-- A card's timer dressed as the cast bar (on), or given back to the other bars.
function LOOT.CastBar(card, on)
	if not on then
		if card.castOn then
			card.castOn = false
			card.castFrame:Hide()
			card.castPip:Hide()
			card.track:SetTexCoord(0, 1, 0, 1)
			card.bar:SetTexCoord(0, 1, 0, 1)
		end
		return
	end
	if not card.castFrame then
		card.castFrame = card:CreateTexture(nil, "ARTWORK", nil, 1)
		card.castFrame:SetAtlas("ui-castingbar-frame")
		card.castFrame:SetPoint("TOPLEFT", card.track, "TOPLEFT", -1, 1)
		card.castFrame:SetPoint("BOTTOMRIGHT", card.track, "BOTTOMRIGHT", 1, -1)
		card.castPip = card:CreateTexture(nil, "OVERLAY")
		card.castPip:SetAtlas("ui-castingbar-pip")
		local pip = LOOT.cast.pip
		card.castPip:SetSize(14 * (pip.width or 6) / (pip.height or 22), 14)
		card.castPip:SetPoint("CENTER", card.bar, "RIGHT")
	end
	card.castOn, card.castFill = true, nil -- (the fill: Drain's, by the time left)
	card.track:SetPoint("BOTTOMLEFT", 7, 5)
	card.track:SetPoint("BOTTOMRIGHT", -7, 5)
	card.track:SetHeight(8)
	card.track:SetAtlas("ui-castingbar-background")
	card.bar:SetHeight(8)
	card.bar:SetVertexColor(1, 1, 1, 1)
end

-- A card in the look: its panel, text and the time left's bar.
local function StyleCard(card, look)
	card.styled = styleVersion
	StylePanel(card, look)
	local classic = Classic(look)
	card:SetWidth(classic and LOOT.W or CARD_W)
	card.classic = classic
	card.wash:SetShown(not classic and look.rollPanel ~= "none")
	card.frame:ClearAllPoints()
	card.frame:SetPoint("TOPLEFT", classic and LOOT.ICON_X or INSET + 1,
		classic and -LOOT.ICON_Y or -INSET + 1)
	card.item:ClearAllPoints()
	if classic then
		card.item:SetPoint("TOPLEFT", card, "TOPLEFT", 61, -15)
	else
		card.item:SetPoint("TOPLEFT", card.frame, "TOPRIGHT", 9, -3)
	end
	card.close:ClearAllPoints()
	card.close:SetPoint("TOPRIGHT", classic and -3 or -5, classic and -3 or -5)
	LOOT.Close(card.close, classic)
	-- (Both item lines' right ends: Layout's again, by the look's room.)
	card.dockTop = nil
	card.passed:SetWidth((classic and LOOT.W or CARD_W) - 2 * (classic and CLASSIC_X + 4 or INSET))
	card.track:ClearAllPoints()
	card.bar:ClearAllPoints()
	card.bar:SetPoint("LEFT", card.track, "LEFT", classic and 0 or 1, 0)
	if classic then
		card.track:SetPoint("BOTTOMLEFT", 3, 2)
		card.track:SetPoint("BOTTOMRIGHT", -3, 2)
		if not card.qborder then
			card.qborder = card:CreateTexture(nil, "OVERLAY")
			card.qborder:SetSize(ICON + 8, ICON + 8)
			card.qborder:SetPoint("CENTER", card.frame, "CENTER", 0, -2)
			card.nameBox = LOOT.Box(card)
			card.nameBox:SetPoint("TOPLEFT", 53, -10)
			card.nameBox:SetHeight(38)
			card.listBox = LOOT.Box(card)
		end
	else
		card.track:SetPoint("TOPLEFT", INSET, -(HEAD - 3))
		card.track:SetPoint("TOPRIGHT", -INSET, -(HEAD - 3))
		if card.qborder then
			card.qborder:Hide()
			LOOT.Show(card.nameBox.pieces, false)
			LOOT.Show(card.listBox.pieces, false)
		end
	end
	LOOT.NameRight(card, -(INSET + 20 + (classic and 4 or 0)))
	for _, text in ipairs({ card.item, card.itemSmall, card.status, card.passed }) do StyleText(text, look) end
	local cast = classic and LOOT.CastArt()
	LOOT.CastBar(card, cast)
	if cast then return end
	-- (Classic without the cast art: the popup's own bar, black under yellow.)
	if classic then
		card.track:SetHeight(8)
		card.track:SetColorTexture(0, 0, 0, 1)
		card.bar:SetHeight(8)
		card.bar:SetTexture(LOOT.BAR)
		card.bar:SetVertexColor(1, 1, 0)
		return
	end
	local height = look.rollBarHeight
	card.track:SetHeight(height + 2)
	card.track:SetColorTexture(0, 0, 0, tonumber(look.rollBarGround) or 0.6)
	card.bar:SetHeight(height)
	-- (Flat, or the game's: a color of its own, BarColor's; else the texture, tinted.)
	if look.rollBarTexture == "flat" or not ns.SetStyleTexture(card.bar, look.rollBarTexture) then
		card.bar:SetVertexColor(1, 1, 1, 1) -- (BarColor's colour texture, untinted)
	end
end

-- The time left's bar in its color: the item's quality's (r, g, b), gold or the page's own.
local function BarColor(card, look, r, g, b)
	if look.rollBarColor == "gold" then
		r, g, b = unpack(GOLD)
	elseif look.rollBarColor == "custom" then
		r, g, b = look.rollBarR, look.rollBarG, look.rollBarB
	end
	if Classic(look) then return end -- (the popup's yellow, StyleCard's)
	if look.rollBarTexture ~= "flat" and ns.StyleTexturePath(look.rollBarTexture) then
		card.bar:SetVertexColor(r, g, b, 0.9)
	else
		card.bar:SetColorTexture(r, g, b, 0.9)
	end
end

-- The time left's bar with left (1 whole, 0 gone) of its width.
local function Drain(card, left)
	local width = card.castOn and LOOT.W - 14 or card.classic and LOOT.W - 6 or CARD_W - 2 * INSET - 2
	card.bar:SetWidth(math.max(1, width * left))
	if not card.castOn then return end
	-- (the fill is cut to what's left, not squeezed; a new file only as it turns red)
	local name = left <= 0.25 and "red" or "fill"
	local fill = LOOT.cast[name]
	if card.castFill ~= name then
		card.castFill = name
		card.bar:SetTexture(fill.file)
	end
	card.bar:SetTexCoord(fill.leftTexCoord, fill.leftTexCoord + (fill.rightTexCoord - fill.leftTexCoord) * left,
		fill.topTexCoord, fill.bottomTexCoord)
end
ns.RollDrain = Drain -- (Dev/RollLookTest.lua, Tools/offline/rolllooks.lua)

-- Still choosing, Classic: the game's pending dots in the icon's place, one to
-- three (count; nil: none). Made the first time a row needs them.
local function PendingDots(row, count)
	if not count then
		if row.dots then
			for _, dot in ipairs(row.dots) do dot:Hide() end
		end
		return
	end
	if not row.dots then
		row.dots = {}
		for i = 1, 3 do
			local dot = row:CreateTexture(nil, "ARTWORK")
			dot:SetAtlas("lootroll-pendingdot")
			dot:SetSize(4, 4)
			dot:SetPoint("LEFT", 4 + (i - 1) * 5, 0)
			row.dots[i] = dot
		end
	end
	for i, dot in ipairs(row.dots) do dot:SetShown(i <= count) end
end

-- The status line under the item's name.
local function StatusText(info, chosen, total)
	if info.winner then
		local text = L["%s won"]:format(ClassText(info.winner.playerName, info.winner.playerClass))
		if info.winner.state then
			text = text .. "  |cff999999" .. StateName(info.winner.state) .. "|r"
		end
		return text
	elseif info.allPassed then
		return "|cff999999" .. L["Everyone passed"] .. "|r"
	elseif info.isTied then
		return "|cffffd100" .. L["Tied: rolling again"] .. "|r"
	elseif info.playerRollState == NO_ROLL then
		-- (anyone in on need already? in red, while you choose)
		local needs = 0
		for _, roll in ipairs(info.rollInfos or {}) do
			if not roll.isSelf and (roll.state == NEED or roll.state == NEED_OFF) then
				needs = needs + 1
			end
		end
		if needs > 0 then
			return "|cffff5a4a" .. (needs == 1 and L["1 need"] or L["%d needs"]:format(needs)) .. "|r"
		end
	end
	return L["%d of %d chosen"]:format(chosen, total)
end

-- "." to "..." and round again, for players still choosing.
local function Dots()
	return ("."):rep(math.floor(GetTime() * 2.5) % 3 + 1)
end

-- When each number shows: new ones queue up behind those already waiting,
-- lowest first and the winner last. True while some are still to come.
-- (One list and one order, kept: Layout runs ten times a second while a
-- roll's on, the page's preview at each pick; nothing made per call.)
local fresh = {}
local function RevealOrder(a, b)
	if (a.isWinner and true or false) ~= (b.isWinner and true or false) then
		return b.isWinner and true or false
	end
	return a.roll < b.roll
end
local function ScheduleReveals(drop, now)
	drop.reveal = drop.reveal or {}
	wipe(fresh)
	for _, roll in ipairs(drop.info.rollInfos or NONE) do
		if type(roll.roll) == "number" and not drop.reveal[roll.playerName or "?"] then
			fresh[#fresh + 1] = roll
		end
	end
	if #fresh > 1 then table.sort(fresh, RevealOrder) end
	for _, roll in ipairs(fresh) do
		local at = drop.instant and 0 or math.max(now, drop.nextReveal or 0)
		drop.reveal[roll.playerName or "?"] = at
		drop.nextReveal = at + REVEAL_GAP
	end
	return not drop.instant and now < (drop.nextReveal or 0) - REVEAL_GAP
end

-- Its roll is done (or long overdue) and every number's out.
local function Settled(drop)
	return (Done(drop.info) or drop.expired)
		and not (not drop.instant and drop.nextReveal and GetTime() < drop.nextReveal)
end

-- The game doesn't always say a roll's over (no winner, no "all passed"):
-- once its time's up it's asked again each second, and a few seconds on it's
-- taken as over. (Its time can't be told? Three minutes from when it came up.)
local OVERDUE = 5
local function CheckOverdue(drop, now)
	if Done(drop.info) or not drop.encounterID then
		return
	end
	drop.seenAt = drop.seenAt or now
	local gone = TimeGone(drop.info)
	if not (gone and gone >= 1) and now - drop.seenAt < 180 then
		return
	end
	drop.overAt = drop.overAt or now
	if now - (drop.askedAt or 0) >= 1 then
		drop.askedAt = now
		local ok, info = pcall(History.GetSortedInfoForDrop, drop.encounterID, drop.lootListID)
		if ok and type(info) == "table" then
			drop.info = info
		end
	end
	drop.expired = now - drop.overAt > OVERDUE
end

-- You've still to pick on this one: the game's roll frame is up for it.
local function YourChoiceDue(info)
	for _, roll in ipairs(info.rollInfos or {}) do
		if roll.isSelf then
			return roll.state == NO_ROLL
		end
	end
	return false
end

-- (FillCard's drop, time and winner while it fills a card: its order and
-- Revealed read them, no closure made per call.)
local revealDrop, revealNow, sortWinner
local function Revealed(roll)
	local at = type(roll.roll) == "number" and revealDrop.reveal[roll.playerName or "?"]
	return at and at <= revealNow
end
-- (need before greed, as the game decides it; then by the numbers out so
-- far: rows climb as they come in)
local function RowOrder(a, b)
	local wa, wb = sortWinner and a.isWinner or false, sortWinner and b.isWinner or false
	if wa ~= wb then
		return wa and true or false
	end
	local oa, ob = ORDER[a.state] or 9, ORDER[b.state] or 9
	if oa ~= ob then
		return oa < ob
	end
	local ra, rb = Revealed(a) and a.roll or -1, Revealed(b) and b.roll or -1
	if ra ~= rb then
		return ra > rb
	end
	return SortRolls(a, b)
end

-- Fills a card from a drop; returns its height. (Its lists kept on the card
-- and wiped, its wash only set when it changes: Layout runs it ten times a
-- second while a roll's on, and each CreateColor is a table.)
local function FillCard(card, drop)
	local info = drop.info
	local now = GetTime()
	local look = Look()
	local classic = Classic(look)
	-- (The look read live can be ahead of RefreshRollStyle: the settings page
	-- draws its preview first. Every card and row is then dressed again.)
	if not forced and classic ~= dressedClassic then
		dressedClassic = classic
		styleVersion = styleVersion + 1
	end
	if card.styled ~= styleVersion then
		StyleCard(card, look)
	end
	local revealing = ScheduleReveals(drop, now)
	revealDrop, revealNow = drop, now
	-- (the winner's only shown once every number is out)
	local winner = info.winner and not revealing
	local done = info.allPassed or winner
	local r, g, b = QualityColor(info.itemHyperlink)
	card.link = info.itemHyperlink
	card.icon:SetTexture(info.testIcon or ItemIcon(info.itemHyperlink))
	-- (Plain, while you choose: the game's roll frame has the icon and name, so
	-- just the name, small. Classic always shows its icon: the user, 2026-12-21.)
	local compact = not classic and YourChoiceDue(info)
	card.icon:SetShown(not compact)
	card.frame:SetShown(not compact)
	card.hover:SetShown(not compact)
	card.item:SetShown(not compact)
	card.itemSmall:SetShown(compact)
	card.status:ClearAllPoints()
	if compact then
		card.status:SetPoint("TOPLEFT", card.itemSmall, "BOTTOMLEFT", 0, -3)
	else
		card.status:SetPoint("TOPLEFT", card.item, "BOTTOMLEFT", 0, -5)
	end
	card.status:SetPoint("RIGHT", card, "RIGHT", -(INSET + (card.dockTop and 44 or 20) + (classic and 4 or 0)), 0) -- (clear of the x, and the dock button on the top panel)
	card.item:SetText(ItemText(info.itemHyperlink) or "")
	card.itemSmall:SetText(ItemText(info.itemHyperlink) or "")
	card.frame:SetColorTexture(r, g, b, 0.9)
	BorderColor(card, r, g, b, done and 0.5 or 1)
	local washAlpha = done and 0.1 or 0.2
	if card.washR ~= r or card.washG ~= g or card.washB ~= b or card.washA ~= washAlpha then
		card.washR, card.washG, card.washB, card.washA = r, g, b, washAlpha
		Gradient(card.wash, r, g, b, washAlpha, 0)
	end
	BarColor(card, look, r, g, b)
	if classic then
		local quality = ItemQuality(info.itemHyperlink) or 1
		if card.quality ~= quality then
			card.quality = quality
			card.qborder:SetAtlas("loottoast-itemborder-" .. (QUALITY_BORDER[quality] or "white"))
			-- (The edge in the quality's color, as the popup's: GroupLootFrame.lua.
			-- Its nine pieces follow the iron, card.loot[1].)
			for i = 2, #card.loot do card.loot[i]:SetVertexColor(r, g, b) end
		end
		card.qborder:SetShown(not compact)
		card.frame:SetShown(false) -- (the border's in the colored square's place)
		LOOT.Show(card.nameBox.pieces, not compact)
	end

	card.rollList = card.rollList or {}
	card.passedList = card.passedList or {}
	local rolls, passed = card.rollList, card.passedList
	wipe(rolls)
	wipe(passed)
	local chosen, total = 0, 0
	for _, roll in ipairs(info.rollInfos or NONE) do
		total = total + 1
		if roll.state ~= NO_ROLL then
			chosen = chosen + 1
		end
		if roll.state == PASS and not roll.isWinner then
			passed[#passed + 1] = ShortName(roll.playerName) or "?"
		else
			rolls[#rolls + 1] = roll
		end
	end
	sortWinner = winner
	table.sort(rolls, RowOrder)
	-- (Show's Winner: just the winner, once out; no passes or counts. A click
	-- still lists everyone.)
	local winnerOnly = not drop.expanded and WinnerOnly(info)
	if winnerOnly then
		for i = #rolls, 1, -1 do
			if not (winner and rolls[i].isWinner) then
				table.remove(rolls, i)
			end
		end
		wipe(passed)
	end
	-- (rollBest<Q>: only the best pick anyone's made counts, need over greed:
	-- the lower ones can't win, so they're only counted; those still choosing stay)
	local lower = 0
	if not winnerOnly and QualityRule("Best", ItemQuality(drop.info and drop.info.itemHyperlink))
		and not drop.expanded then
		local best
		for _, roll in ipairs(rolls) do
			if roll.state ~= NO_ROLL then
				best = math.min(best or 9, ORDER[roll.state] or 9)
			end
		end
		for i = #rolls, 1, -1 do
			local roll = rolls[i]
			if best and roll.state ~= NO_ROLL and (ORDER[roll.state] or 9) > best and not roll.isWinner
				and not (roll.isSelf and Get("rollShowSelf")) then
				table.remove(rolls, i)
				lower = lower + 1
			end
		end
	end
	if info.winner and not winner then
		card.status:SetText("|cffffd100" .. L["Rolling..."] .. "|r")
	else
		card.status:SetText(StatusText(info, chosen, total))
	end

	-- (not while the game's roll frame is up for you: it has its own)
	local gone = not Done(info) and not YourChoiceDue(info) and TimeGone(info)
	card.track:SetShown(gone and true or false)
	card.bar:SetShown(gone and gone < 1 or false)
	if card.castOn then
		card.castFrame:SetShown(card.track:IsShown())
		card.castPip:SetShown(card.bar:IsShown())
	end
	if gone then
		Drain(card, 1 - gone)
	end

	local y = compact and -(INSET + 32)
		or -(HEAD + (classic and 8 or 6 + math.max(0, look.rollBarHeight - 3)))
	local wide = classic and LOOT.W or CARD_W
	local rowsTop = y
	local maxRows = (drop.expanded or winnerOnly) and #rolls or MaxRows(drop)
	-- (rollShowSelf: yours always listed, one row more under the few if it's further down)
	if Get("rollShowSelf") and maxRows < #rolls then
		for i = maxRows + 1, #rolls do
			if rolls[i].isSelf then
				table.insert(rolls, maxRows + 1, table.remove(rolls, i))
				maxRows = maxRows + 1
				break
			end
		end
	end
	local more = #rolls - maxRows
	for i = 1, math.max(#rolls, #card.rows) do
		local row = card.rows[i]
		local roll = i <= maxRows and rolls[i]
		if roll then
			row = row or NewRow(card)
			card.rows[i] = row
			if row.styled ~= styleVersion then
				StyleRow(row, look)
			end
			row:SetPoint("TOPLEFT", classic and CLASSIC_X or INSET - 4, y)
			if classic then row:SetWidth(wide - 2 * CLASSIC_X) end
			SetStateIcon(row.icon, roll.state, classic, RowHeight(look) - 2)
			SetPickWord(row.pick, roll.state, look)
			row.name:SetText(ClassText(roll.playerName, roll.playerClass))
			local choosing = roll.state == NO_ROLL
			-- (still choosing: faint, dots ticking; once it's won, the rest step back)
			local won = winner and roll.isWinner
			row.name:SetAlpha(choosing and 0.45 or (done and not won) and 0.7 or 1)
			-- (the winner's number in its color, unless the page says plain)
			local mark = won and look.rollWinner ~= "plain"
			if Revealed(roll) then
				row.roll:SetText(look.rollNumbers and roll.roll or "")
				local color = row.winnerColor
				row.roll:SetTextColor(mark and color[1] or 0.85, mark and color[2] or 0.85, mark and color[3] or 0.85)
				-- (just out: it pops in, once)
				drop.popped = drop.popped or {}
				local name = roll.playerName or "?"
				if not drop.popped[name] then
					drop.popped[name] = true
					if not drop.instant then
						row.pop:Stop()
						row.pop:Play()
					end
				end
			elseif type(roll.roll) == "number" then
				row.roll:SetText("") -- (its turn's coming)
			elseif choosing and not (classic and look.rollPicks ~= "words") then
				row.roll:SetText(Dots())
				row.roll:SetTextColor(0.5, 0.5, 0.5)
			else
				row.roll:SetText("")
			end
			PendingDots(row, classic and choosing and look.rollPicks ~= "words"
				and math.floor(GetTime() * 2.5) % 3 + 1 or nil)
			row.lit:SetShown(won and look.rollWinner == "lit" or false)
			row.crown:SetShown(mark or false)
			row:Show()
			y = y - RowHeight(look)
		elseif row then
			row:Hide()
		end
	end
	card.lineList = card.lineList or {}
	local lines = card.lineList
	wipe(lines)
	if more > 0 then
		lines[#lines + 1] = L["and %d more"]:format(more)
	end
	if lower > 0 then
		lines[#lines + 1] = L["Uncounted: %d"]:format(lower)
	end
	if #passed > MAX_PASSED and not drop.expanded then
		lines[#lines + 1] = L["Passed: %s"]:format(#passed)
	elseif #passed > 0 then
		lines[#lines + 1] = L["Passed: %s"]:format(table.concat(passed, ", "))
	end
	-- (something left out: a click lists it all; listed, a click goes back)
	card.cut = more > 0 or lower > 0 or #passed > MAX_PASSED
	if card.cut or drop.expanded then
		lines[#lines + 1] = "|cff808080" .. (drop.expanded and L["Click to show fewer"]
			or L["Click to list everyone"]) .. "|r"
	end
	-- (the lines can be turned off, in a party or dungeon and in a raid apart; a click still works)
	if #lines > 0 and Get("rollFooter" .. RollGroup()) then
		if classic then card.passed:SetWidth(wide - 2 * (CLASSIC_X + 4)) end
		card.passed:SetText(table.concat(lines, "\n"))
		card.passed:ClearAllPoints()
		card.passed:SetPoint("TOPLEFT", classic and CLASSIC_X + 4 or INSET, y - 4)
		card.passed:Show()
		y = y - 4 - card.passed:GetStringHeight()
	else
		card.passed:Hide()
	end
	if not classic then
		return -y + INSET
	end
	-- (The recessed box round the rows and lines, the popup's bar under it.)
	local box = card.listBox
	local filled = y < rowsTop
	local under = gone and 16 or 6
	LOOT.Show(box.pieces, filled)
	if box.top ~= rowsTop or box.under ~= under then
		box.top, box.under = rowsTop, under
		box:ClearAllPoints()
		box:SetPoint("TOPLEFT", card, "TOPLEFT", CLASSIC_X - 3, rowsTop + 4)
		box:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -(CLASSIC_X - 3), under)
	end
	return -y + 4 + under
end

Layout = function()
	if not window then
		return
	end
	local classic = Classic(Look())
	window.gap = classic and LOOT.GAP or GAP
	-- (the window is the first column's width, so it stays put under the
	-- game's roll frames; the second column hangs off its right, or its left
	-- beside them on the left, clear of them)
	local y, lowest = 0, 0
	for i = 1, math.max(#shown, #cards) do
		local card = cards[i]
		local drop = shown[i]
		if i == PER_COLUMN + 1 then
			y = 0
		end
		if drop then
			card = card or NewCard(i)
			card:SetHeight(FillCard(card, drop))
			-- (centred in the window's width, the popup's middle)
			local x = classic and (CARD_W - LOOT.W) / 2 or 0
			card:ClearAllPoints()
			card:SetPoint("TOPLEFT",
				x + (i > PER_COLUMN and (CARD_W + GAP) * (RollPlace() == "left" and -1 or 1) or 0), y)
			if card.key ~= drop.key then
				card.fadeOut:Stop() -- (a panel moving up to fill a gap isn't the one that faded)
				card.key = drop.key
			end
			-- (not while it's fading in or out: Layout runs ten times a second while
			-- a roll's on, and that would flash it full each time)
			if not (card.fade:IsPlaying() or card.fadeOut:IsPlaying()) then
				card:SetAlpha(1)
			end
			if not drop.appeared then -- (fades in once, not again when it moves up)
				drop.appeared = true
				card.fade:Play()
			end
			-- (The dock button on the top panel only; its item name kept clear of
			-- it. Set only as it changes: Layout runs ten times a second in a roll.)
			if card.dock then
				-- (Not in the welcome window's demo: it changes a real setting.)
				local top, docked = i == 1 and not ns.rollDemoSpot, RollPlace() ~= "separate"
				if card.dockTop ~= top then
					card.dockTop = top
					card.dock:SetShown(top)
					LOOT.NameRight(card,-(INSET + (top and 44 or 20) + (classic and 4 or 0)))
				end
				if top and card.dock.docked ~= docked then
					card.dock.docked = docked
					DockIcon(card.dock.glyph, docked)
				end
			end
			card:Show()
			y = y - card:GetHeight() - GAP
			lowest = math.min(lowest, y)
		elseif card then
			card.key = nil
			card:Hide()
		end
	end
	-- (nothing to show, from /cine rolls: a panel saying so)
	if window.empty.styled ~= styleVersion then
		window.empty.styled = styleVersion
		StylePanel(window.empty, Look())
		StyleText(window.empty.text, Look())
	end
	window.empty:SetShown(#shown == 0)
	if #shown == 0 then
		lowest = -window.empty:GetHeight()
	end
	local height = math.max(1, -lowest)
	window:SetHeight(height)
	-- (Just shown or a new height: the game's frames lifted again if ours now
	-- reach the bars, ns.RollPanelBottom. Not every tick: Layout runs ten
	-- times a second while a roll's on.)
	if window.liftHeight ~= height and window:IsShown() then
		window.liftHeight = height
		if ns.LiftRolls then
			ns.LiftRolls()
		else
			window.placedX = nil -- (placed again next tick, and kept clear of the bars: Place)
		end
	end
end

-- Where our panels go, in UIParent's units (top centre): just under the
-- game's roll frames while they're up (choose there, seeing the picks so far
-- here), else in their place: where they are, else where they were dropped
-- (dragPanels), else where they last were. Nil before any of that.
local lastX, lastTop
local function Number(value)
	return type(value) == "number" and not Secret(value) and value or nil
end

-- The game's roll frames up now (still to pick on): the box round them, in
-- UIParent's units (left, right, top, bottom), or nil. (Their own edges: they
-- don't sit inside GroupLootContainer's.)
local function RollFramesBox()
	local uiScale = UIParent:GetEffectiveScale()
	local left, right, top, bottom
	-- (i 0: the dev test's stand-in for a roll frame, Dev/RollSpotTest.lua
	-- look: the game's own won't show without a real roll. Nil for players.)
	for i = ns.rollFramesStandIn and 0 or 1, 10 do
		local frame = i == 0 and ns.rollFramesStandIn or _G["GroupLootFrame" .. i]
		if not frame then
			break
		end
		if ns.Flag(frame:IsVisible()) then
			local scale = frame:GetEffectiveScale() / (uiScale > 0 and uiScale or 1)
			local l, r, t, b = Number(frame:GetLeft()), Number(frame:GetRight()), Number(frame:GetTop()),
				Number(frame:GetBottom())
			if l and r and t and b then
				l, r, t, b = l * scale, r * scale, t * scale, b * scale
				left, right = math.min(left or l, l), math.max(right or r, r)
				top, bottom = math.max(top or t, t), math.min(bottom or b, b)
			end
		end
	end
	if left then
		return left, right, top, bottom
	end
end

-- GroupLootContainer's top centre, in UIParent's units: where it is, else
-- where it was dropped (dragPanels). Nil if neither.
local function ContainerTop()
	local box = GroupLootContainer
	if not (box and box.GetPoint) then
		return nil
	end
	local uiScale = UIParent:GetEffectiveScale()
	local scale = box:GetEffectiveScale() / (uiScale > 0 and uiScale or 1)
	local left, top, width = Number(box:GetLeft()), Number(box:GetTop()), Number(box:GetWidth())
	if left and top and width then
		return (left + width / 2) * scale, top * scale
	end
	local spot = ns.PanelSpot and ns.PanelSpot("GroupLootContainer")
	if spot and spot[1] == "TOPLEFT" and spot[2] == "BOTTOMLEFT" and width then
		return (spot[3] + width / 2) * scale, spot[4] * scale
	end
end

-- How far the game's roll frames sat from their container's top centre, last
-- seen (they don't sit inside it): their place once they've gone.
local offsetX, offsetY = 0, 0
local halfWidth -- half the game's roll frames' width, last seen

-- How far right of the game's roll frames' centre ours sit with rollPlace
-- "right" (their tops level, ours just past their right edge), left of it
-- with "left"; else 0.
local function BesideShift()
	local place = RollPlace()
	if place ~= "right" and place ~= "left" then
		return 0
	end
	local half = halfWidth
	if not half then
		local width = GroupLootContainer and Number(GroupLootContainer:GetWidth())
		half = width and width > 0 and width / 2 or CARD_W / 2
	end
	return (half + GAP + CARD_W / 2) * (place == "left" and -1 or 1)
end

local function RollsTop()
	local boxX, boxTop = ContainerTop()
	-- (the game's frames up: just under the lowest, or beside them, and their place remembered)
	local left, right, top, bottom = RollFramesBox()
	if left then
		lastX, lastTop = (left + right) / 2, top
		halfWidth = (right - left) / 2
		if boxX then
			offsetX, offsetY = lastX - boxX, lastTop - boxTop
		end
		if BesideShift() ~= 0 then
			return lastX + BesideShift(), top
		end
		return lastX, bottom - (window and window.gap or GAP)
	end
	if boxX then
		lastX, lastTop = boxX + offsetX, boxTop + offsetY
	end
	return lastX and lastX + BesideShift(), lastTop
end

local ownDrag = false -- dragging our panels on their own (the game's frames have no place yet)

-- With rollPlace "separate", our panels have a place of their own, apart from the
-- game's roll frames: where last dropped (rollSpot, shares of the screen:
-- ns.SpotShares). Never dropped, they come up by the game's frames as usual.
-- Their top centre, in their own units.
local function OwnSpot()
	local spot = RollPlace() == "separate" and ns.db and ns.db.rollSpot
	if type(spot) ~= "table" or not ns.SpotFromShares then
		return nil
	end
	if spot.left ~= nil then
		local left, top, width = ns.SpotFromShares(window, spot)
		if left then
			return left + width / 2, top
		end
		return nil
	end
	-- (Saved before spots were shares, as the top centre: made one against
	-- this screen.)
	if type(spot[1]) == "number" and type(spot[2]) == "number" then
		local width, height = Number(window:GetWidth()), Number(window:GetHeight())
		local shares = width and height and ns.SpotShares(window, spot[1] - width / 2, spot[2], width, height)
		if shares then
			ns.db.rollSpot = shares
		end
		return spot[1], spot[2]
	end
end

-- Where the game's roll frames are (their top, centred), so its frame and
-- then our panel come up in the same spot; else a spot of our own.
local function Place()
	if ownDrag then
		return
	end
	-- (The welcome window's demo: beside it, not behind it, ShowMe.lua.)
	local x, top
	if ns.rollDemoSpot then x, top = ns.rollDemoSpot(window) end
	if not x then x, top = OwnSpot() end
	local follows = not x
	if not x then
		x, top = RollsTop()
	end
	if x and (x ~= window.placedX or top ~= window.placedTop) then
		window.placedX, window.placedTop = x, top
		window:ClearAllPoints()
		window:SetPoint("TOP", UIParent, "BOTTOMLEFT", x, top)
		-- (By the game's frames with Quality of life left out: nothing lifts
		-- them, so ours keep clear of the bars on their own, the shared rule.
		-- With it, CenterPanels lifts both, ns.RollPanelBottom.)
		if follows and not ns.LiftRolls and ns.KeepAboveBars then
			ns.KeepAboveBars(window)
		end
		return
	elseif x then
		return
	end
	window.placedX = nil
	window:ClearAllPoints()
	local across, up = ns.ScreenShift() -- (the screen the game is on: Effects.lua)
	window:SetPoint("LEFT", UIParent, "CENTER", 240 + across, 80 + up)
end

-- The top panel's dock button (DockButton): docked (Down, Right, Left) ->
-- Separate, kept where it is now (rollSpot, as a drop saves it) so it can be
-- dragged from there; Separate -> the place before that (rollDockPlace; the
-- user, 2026-12-11), Right if none's known. Not in the welcome window's demo
-- (no button there either). Per click. Card Tools/audits/2026-12-11-roll-dock-back.md.
DEFAULTS.rollDockPlace = "right" -- while detached: where Dock goes back to
function ns.RollDockToggle()
	if not (ns.db and window) or ns.rollDemoSpot then return end
	local place = RollPlace()
	if place == "separate" then
		local back = ns.db.rollDockPlace
		ns.db.rollPlace = (back == "down" or back == "left") and back or "right"
		ns.db.rollDockPlace = DEFAULTS.rollDockPlace -- (done with: nothing left changed)
	else
		ns.db.rollDockPlace = place
		local left, top = Number(window:GetLeft()), Number(window:GetTop())
		if left and top and ns.SpotShares then
			ns.db.rollSpot = ns.SpotShares(window, left, top, window:GetWidth(), window:GetHeight())
		end
		ns.db.rollPlace = "separate"
	end
	if ns.RefreshRollWindow then ns.RefreshRollWindow() end
	window.placedX = nil
	Place()
	Layout()
	if ns.RefreshOptions then ns.RefreshOptions() end -- (Popup location on an open page)
	-- (The tooltip under the mouse says the new state.)
	local dock = cards[1] and cards[1].dock
	if dock and dock:IsMouseOver() and dock:GetScript("OnEnter") then dock:GetScript("OnEnter")(dock) end
end

-- (The bottom bars faded in or out, Quality of life left out: our panels by
-- the game's frames placed again, clear of bars come back or back by the
-- game's frames with them gone. With it, CenterPanels moves both. A spot the
-- player dropped (OwnSpot) or a drag: Place keeps it. Card
-- Tools/audits/2026-12-10-bars-fade-replace.md. Per fade, never per frame.)
if ns.OnBottomBarsSeen then
	ns.OnBottomBarsSeen(function()
		if window and window:IsShown() and not ns.LiftRolls then
			window.placedX = nil
			Place()
		end
	end)
end

-- Our panels' bottom in UIParent's units, and their left and right, while
-- they follow the game's roll frames: Popup location Down (under them), Right
-- or Left (beside them, tops level: taller than the game's frames, they reach
-- lower), or Separate never dropped (under them, as Down). Placed by the
-- game's frames, else in their place once they've gone (RollsTop). Nil when
-- not shown there. CenterPanels lifts the game's frames until this clears the
-- bottom action bars too (a player's shot: with bars unmoved the game put its
-- frames just above them, and ours hung over the bars; cards
-- Tools/audits/2026-12-10-rolls-lift-roll-vision.md, 2026-12-10-windows-clear-bars.md).
function ns.RollPanelBottom()
	if not (window and window:IsShown()) or ownDrag or ns.rollDemoSpot or OwnSpot() then
		return nil
	end
	local height, width = Number(window:GetHeight()), Number(window:GetWidth())
	if not (height and width) then
		return nil
	end
	local uiScale = UIParent:GetEffectiveScale()
	local scale = window:GetEffectiveScale() / (uiScale > 0 and uiScale or 1)
	height, width = height * scale, width * scale
	local beside = BesideShift() ~= 0
	local x, top
	local left, right, framesTop, framesBottom = RollFramesBox()
	if left then
		x, top = (left + right) / 2, beside and framesTop or framesBottom - (window.gap or GAP)
	else
		local boxX, boxTop = ContainerTop()
		if not boxX then
			return nil
		end
		x, top = boxX + offsetX, boxTop + offsetY
	end
	x = x + BesideShift()
	return top - height, x - width / 2, x + width / 2
end

local function Close()
	pinned = false
	testing = nil
	wipe(shown)
	if window then
		window.fadeOut:Stop()
		window:Hide()
		window:SetAlpha(1)
		window.liftHeight = nil
	end
	EndHeld()
end

---------------------------------------------------------------------------
-- Another roll addon (rollFade: ours stays away). Three signs:
--   a roll addon of the few known to take over the game's roll frames, loaded
--   (ElvUI only with its Loot Roll on);
--   the game's roll frames never told of rolls (UIParent off START_LOOT_ROLL);
--   a roll ours to pick on and none of the game's roll frames shown since, a
--   moment in (shown, not visible: our own fading of the UI doesn't count; a
--   pick made in that moment hid it, but it showed). Checked at every roll.
local IsLoaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
local KNOWN = { "XLoot_Group" }
local takenOver = false -- the last roll's frames: none shown (the third sign)

local function ElvUIRolls()
	local ok, on = pcall(function()
		local E = _G.ElvUI and _G.ElvUI[1]
		return E and E.private and E.private.general and E.private.general.lootRoll
	end)
	return ok and on == true
end

-- What's got the rolls (a name, for the log and /cine debug rolls), or nil.
-- A supported addon's own (ElvUI's Loot Roll) goes by its Addon Conflicts
-- pick: Theirs (or unpicked) has the rolls; Ours or Both, ours shows (its
-- bars, under it, turn off the game's roll frames, the other signs).
local function Competitor()
	local row, pick = ns.ConflictState("rolls")
	if row then
		if pick == "theirs" then return row.addon .. "'s Loot Roll" end
		return nil
	end
	for _, name in ipairs(KNOWN) do
		if IsLoaded and ns.Flag(IsLoaded(name)) then
			return name
		end
	end
	if ns.AddonUp("ElvUI") and ElvUIRolls() then
		return "ElvUI's Loot Roll"
	end
	if _G.GroupLootFrame_OpenNewFrame and UIParent.IsEventRegistered then
		local ok, registered = pcall(UIParent.IsEventRegistered, UIParent, "START_LOOT_ROLL")
		if ok and registered == false then
			return "an addon (the game's roll frames are turned off)"
		end
	end
	if takenOver then
		return "an addon (the game's roll frames didn't show)"
	end
end

local function Competing()
	local _, pick = ns.ConflictState("rolls")
	if pick then return pick == "theirs" end -- (Addon Conflicts' pick, whatever rollFade says)
	return ns.Setting("rollFade") and Competitor() ~= nil
end

local frameShown = false -- one of the game's roll frames shown since the last check
local hooked = {}
local function HookRollFrames()
	for i = 1, 10 do
		local frame = _G["GroupLootFrame" .. i]
		if not frame then
			break
		end
		if not hooked[frame] then
			hooked[frame] = true
			ns.TimedHookScript("Visions/RollWindow.lua", frame, "OnShow", function() frameShown = true end)
		end
	end
end
HookRollFrames()

local function AnyRollFrameShown()
	if frameShown then
		return true
	end
	-- (Forever's gamepad UI hides the roll frames and lists the rolls in
	-- GamepadGroupLootRollFrame instead: the game's, not another addon's.
	-- Without this Roll Vision stepped aside after the first roll there.)
	local padList = _G.GamepadGroupLootRollFrame
	if padList and ns.Flag(padList:IsShown()) then
		return true
	end
	for i = 1, 10 do
		local frame = _G["GroupLootFrame" .. i]
		if not frame then
			break
		end
		if ns.Flag(frame:IsShown()) then
			return true
		end
	end
	return false
end

-- One roll's panel goes (its x, or its time's up); the last one fades the lot.
local function Remove(key, byHand)
	for i, drop in ipairs(shown) do
		if drop.key == key then
			if byHand and not Done(drop.info) then
				dismissed[key] = true -- (not brought back by its next update)
			end
			if #shown == 1 then
				if byHand then
					Close()
				elseif not window.fadeOut:IsPlaying() then
					window.fadeOut:Play()
				end
				return
			end
			if byHand then
				table.remove(shown, i)
				Layout()
				return
			end
			-- (its panel fades first, then it goes)
			for _, card in ipairs(cards) do
				if card.key == key and card:IsShown() then
					if not card.fadeOut:IsPlaying() then
						card.fadeOut:Play()
					end
					return
				end
			end
			table.remove(shown, i)
			Layout()
			return
		end
	end
end
RemoveDrop = function(key)
	for i, drop in ipairs(shown) do
		if drop.key == key then
			table.remove(shown, i)
			break
		end
	end
	if #shown == 0 then
		Close()
	else
		Layout()
	end
end
DismissCard = function(card)
	if card.key then
		Remove(card.key, true)
	end
end

local elapsed = 0
local function OnUpdate(self, delta)
	Place() -- (keeping up with the game's roll frames, dragged or laid out again)
	elapsed = elapsed + delta
	if elapsed < 0.1 then
		return
	end
	elapsed = 0
	local now = GetTime()
	local busy, hovered = false, self:IsMouseOver()
	for _, card in ipairs(cards) do -- (the second column's outside the window)
		hovered = hovered or (card:IsShown() and card:IsMouseOver())
	end
	for _, drop in ipairs(shown) do
		CheckOverdue(drop, now)
		if Settled(drop) then
			-- (each goes a while after it's settled; not while you're pointing at them)
			drop.settledAt = hovered and now or drop.settledAt or now
			if not pinned and now - drop.settledAt > LINGER then
				Remove(drop.key)
				return
			end
		else
			drop.settledAt = nil
			busy = true
		end
	end
	if busy or hovered then
		if self.fadeOut:IsPlaying() then
			self.fadeOut:Stop()
			self:SetAlpha(1)
		end
		if hovered then -- (pointing at them brings fading panels back)
			for _, card in ipairs(cards) do
				if card.fadeOut:IsPlaying() then
					card.fadeOut:Stop()
					card:SetAlpha(1)
				end
			end
		end
	end
	if busy then
		Layout() -- (the time bars, the dots, the numbers coming in)
	end
end

-- Dropped after dragging on their own: the game's roll frames are given the
-- same spot (their top left, as dragging them saves it), so they stay together.
local function DragStop()
	window:StopMovingOrSizing()
	window:SetUserPlaced(false)
	ownDrag = false
	if RollPlace() == "separate" then -- (apart: only ours moves, and keeps its spot)
		local left, top = Number(window:GetLeft()), Number(window:GetTop())
		if left and top and ns.db and ns.SpotShares then
			ns.db.rollSpot = ns.SpotShares(window, left, top, window:GetWidth(), window:GetHeight())
		end
		window.placedX = nil
		Place()
		return
	end
	local box = GroupLootContainer
	local left, top = window:GetLeft(), window:GetTop()
	if not (box and type(left) == "number" and type(top) == "number") then
		return
	end
	local uiScale = UIParent:GetEffectiveScale()
	local scale = box:GetEffectiveScale() / (uiScale > 0 and uiScale or 1)
	-- (the container sits off from its frames: by as much the other way; and
	-- beside them, ours are off to their right)
	local centre = left + window:GetWidth() / 2 - BesideShift()
	local x = (centre - offsetX) / scale - box:GetWidth() / 2
	if ns.SavePanelSpot then
		ns.SavePanelSpot("GroupLootContainer", { "TOPLEFT", "BOTTOMLEFT", x, (top - offsetY) / scale })
	end
	lastX, lastTop = centre, top
	window.placedX = nil
	Place()
end
DragStack = function(card)
	card:RegisterForDrag("LeftButton")
	-- (tied to the game's roll frames: dragging moves those, and this follows;
	-- while they have no place, this moves and they're put with it. With
	-- rollPlace "separate", only this moves)
	local withRolls = false
	card:SetScript("OnDragStart", function()
		-- (The welcome window's demo holds it: a drag would only move your real rolls' spot.)
		if ns.rollDemoSpot then return end
		local box = GroupLootContainer
		withRolls = RollPlace() ~= "separate" and ns.DragRolls and box and type(box:GetLeft()) == "number" and not Secret(box:GetLeft()) or false
		if withRolls then
			ns.DragRolls(true)
		else
			ownDrag = true
			window:StartMoving()
		end
	end)
	card:SetScript("OnDragStop", function()
		if withRolls then
			ns.DragRolls(false)
		elseif ownDrag then
			DragStop()
		end
	end)
end
local function CreateWindow()
	-- (only a holder: each roll is a panel of its own, stacked down from it)
	window = CreateFrame("Frame", "CinematicRolls", UIParent)
	window:SetWidth(CARD_W)
	window:SetFrameStrata("MEDIUM")
	window:SetClampedToScreen(true)
	window:SetMovable(true)
	ns.SetOnUpdate(window, OnUpdate)

	local empty = CreateFrame("Button", nil, window)
	empty:SetFrameLevel((window:GetFrameLevel() or 1) + 3)
	empty:SetPoint("TOPLEFT")
	empty:SetPoint("TOPRIGHT")
	empty:SetHeight(36)
	Panel(empty)
	local text = empty:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	text:SetPoint("LEFT", INSET + 2, 0)
	text:SetText(L["No rolls yet."])
	empty.text = text
	CloseButton(empty, function() Close() end)
	DragStack(empty)
	window.empty = empty

	window.fadeIn = FadeIn(window, 0.25)
	window.fadeOut = window:CreateAnimationGroup()
	local out = window.fadeOut:CreateAnimation("Alpha")
	out:SetFromAlpha(1)
	out:SetToAlpha(0)
	out:SetDuration(0.8)
	out:SetSmoothing("IN")
	window.fadeOut:SetScript("OnFinished", function() Close() end)
	window:Hide()
	-- (Try it or Move gone with the window, whatever hid it; not with the whole
	-- UI. After the Hide above: that one ended the first Try it, run q4fdc.)
	window:SetScript("OnHide", function(self)
		if held and not self:IsShown() then EndHeld() end
	end)
end

local function Show()
	if not window then
		CreateWindow()
	end
	window.fadeOut:Stop()
	window:SetAlpha(1)
	if not window:IsShown() then
		Place()
		window:Show()
		window.fadeIn:Play()
	end
	Layout()
end

---------------------------------------------------------------------------
-- The loot history

local function Key(encounterID, lootListID)
	return tostring(encounterID) .. ":" .. tostring(lootListID)
end

local function ListID(info)
	return info.lootListID or info.lootListKey
end

local function Find(key)
	for i, drop in ipairs(shown) do
		if drop.key == key then
			return i, drop
		end
	end
end
FindDrop = Find

-- A drop the game told us about: refreshed if on show, else added if its roll
-- is still going (finished ones turn up after a reload, or someone else's
-- roll ended: not news). Straight away, so you see the others' picks (a need
-- already in?) while you choose in the game's roll frame, just above.
-- (each drop's picks in one line, for the log: "Name:state/roll ...")
local function Picks(info)
	local parts = {}
	for _, roll in ipairs(info.rollInfos or {}) do
		local ok, text = pcall(function()
			return ("%s:%s/%s"):format(ShortName(roll.playerName) or "?", tostring(roll.state),
				tostring(roll.roll))
		end)
		parts[#parts + 1] = ok and text or "secret"
	end
	return #parts > 0 and table.concat(parts, " ") or "none"
end
RollPicks = Picks

-- Whether a drop not on show gets a panel now (Seen's call; the page's
-- preview asks it too): "add", or why not: "off" (its quality's Show is Off),
-- "wait" (Winner: not till it's won), "done" (already over when seen) or
-- "unusable". waitingFor: it was seen as "wait" before.
local function NewDropCall(info, waitingFor)
	if not QualityWanted(info) then
		-- (a quality set to Off: never, even while yours to pick on; the game's
		-- own roll frame still asks)
		return "off"
	elseif WinnerOnly(info) and not Done(info) then
		-- (Winner: its panel once it's won, as it's won; not one already won
		-- before it was seen, as a reload's history)
		return "wait"
	elseif Done(info) and not (WinnerOnly(info) and waitingFor and info.winner) then
		return "done"
	elseif not Wanted(info) and (WinnerOnly(info) or not YourChoiceDue(info)) then
		-- (still yours to pick on: shown whatever Only items you can use says,
		-- so you see the others' picks while you choose; not for Winner)
		return "unusable"
	end
	return "add"
end
local WHY = { off = "skipped: quality off", wait = "skipped: waiting for its winner",
	done = "skipped: already done", unusable = "skipped: unusable", add = "add" }

local function Seen(encounterID, lootListID, info)
	if testing or type(info) ~= "table" then
		return
	end
	if Competing() then
		ns.Log("rolls", "drop skipped: Roll Vision stays away, " .. tostring(Competitor()) .. " has the rolls")
		if not pinned then
			Close()
		end
		return
	end
	local key = Key(encounterID, lootListID)
	local _, drop = Find(key)
	local why
	if drop then
		drop.info = info
		why = "refreshed"
	elseif dismissed[key] then
		why = "skipped: closed by hand"
	else
		why = NewDropCall(info, waiting[key])
		if why == "wait" then
			waiting[key] = true
		elseif why ~= "off" then
			waiting[key] = nil
		end
		why = WHY[why]
	end
	if why == "add" then
		waiting[key] = nil
		table.insert(shown, 1, { key = key, encounterID = encounterID, lootListID = lootListID, info = info,
			instant = WinnerOnly(info) or nil })
		for i = #shown, Panels() + 1, -1 do
			shown[i] = nil
		end
		why = "added"
	end
	ns.Log("rolls", ("drop %s %s: %s; picks %s"):format(key, tostring(ItemText(info.itemHyperlink)), why,
		Picks(info)))
	if why:find("^skipped") then
		return
	end
	Show()
end

local function ScanEncounter(encounterID)
	local ok, drops = pcall(History.GetSortedDropsForEncounter, encounterID)
	if not ok or type(drops) ~= "table" then
		return
	end
	for _, info in ipairs(drops) do
		local listID = ListID(info)
		if listID then
			Seen(encounterID, listID, info)
		end
	end
end

local function AllEncounters()
	local ok, infos = pcall(History.GetAllEncounterInfos)
	return ok and type(infos) == "table" and infos or {}
end

local watcher = CreateFrame("Frame")
watcher:SetScript("OnEvent", function(_, event, encounterID, lootListID)
	-- (Off: nothing at all, first: a roll starting scanned the loot history,
	-- hooked the game's roll frames and set a timer, and each loot event
	-- logged "Roll Vision is off". Audit 2026-11-25.)
	if not Enabled() then return end
	if event == "START_LOOT_ROLL" then
		if held then Close() end -- (a real roll: the sample makes way)
		-- (only for the log: does the loot history have it yet, as you're asked?)
		local open = 0
		for _, encounter in ipairs(AllEncounters()) do
			local ok, drops = pcall(History.GetSortedDropsForEncounter, encounter.encounterID)
			for _, info in ipairs(ok and type(drops) == "table" and drops or {}) do
				if not Done(info) then
					open = open + 1
				end
			end
		end
		ns.Log("rolls", ("roll %s starts (Roll Vision on): loot history has %d unfinished drop(s)"):format(
			tostring(encounterID), open)) -- (on: asked above, Audit 2026-11-25)
		-- (the game's roll frame up a moment in? Not: another addon has it)
		HookRollFrames()
		C_Timer.After(0.5, function()
			local was = takenOver
			takenOver = not AnyRollFrameShown()
			frameShown = false -- (from here on: shown since this check)
			if takenOver ~= was then
				ns.Log("rolls", takenOver and "no game roll frame shown: another addon has the rolls"
					or "game roll frames show again")
			end
			if Competing() and not pinned and not testing then
				Close()
			end
		end)
		return
	end
	if event == "LOOT_HISTORY_UPDATE_DROP" and encounterID and lootListID then
		local ok, info = pcall(History.GetSortedInfoForDrop, encounterID, lootListID)
		if ok then
			Seen(encounterID, lootListID, info)
		end
	elseif event == "LOOT_HISTORY_UPDATE_ENCOUNTER" and encounterID then
		ScanEncounter(encounterID)
	elseif event == "LOOT_HISTORY_CLEAR_HISTORY" and not testing then
		wipe(dismissed)
		wipe(waiting)
		Close()
	end
end)
for _, event in ipairs({ "LOOT_HISTORY_UPDATE_DROP", "LOOT_HISTORY_UPDATE_ENCOUNTER", "LOOT_HISTORY_CLEAR_HISTORY",
	"START_LOOT_ROLL" }) do
	pcall(watcher.RegisterEvent, watcher, event)
end

-- /cine rolls: the latest drops, finished or not, until closed (again closes it).
function ns.ToggleRollWindow()
	if window and window:IsShown() and pinned then
		Close()
		return
	end
	EndHeld()
	testing = nil
	wipe(shown)
	local encounters = AllEncounters()
	for i = #encounters, 1, -1 do -- (oldest first, so the newest ends up on top)
		local encounterID = encounters[i].encounterID
		local ok, drops = pcall(History.GetSortedDropsForEncounter, encounterID)
		if ok and type(drops) == "table" then
			for j = #drops, 1, -1 do
				local listID = ListID(drops[j])
				if listID and Wanted(drops[j]) then
					table.insert(shown, 1, { key = Key(encounterID, listID), encounterID = encounterID,
						lootListID = listID, info = drops[j], instant = Done(drops[j]) })
				end
			end
		end
	end
	for i = #shown, Panels() + 1, -1 do
		shown[i] = nil
	end
	pinned = true
	Show()
end

-- /cine debug rolls: Roll Vision's settings, the window, the game's roll
-- frames, and every drop in the loot history with its picks.
function ns.RollDebug()
	local function Say(line)
		ns.Print(line)
	end
	Say(("Roll Vision %s; panels %d; in combat %s"):format(Enabled() and "on" or "off", Panels(),
		tostring(InCombatLockdown())))
	for _, raid in ipairs({ false, true }) do
		for _, row in ipairs({ { "Uncommon", 2 }, { "Rare", 3 }, { "Epic", 4 }, { "Legendary", 5 } }) do
			Say(("  %s %s: show %s, usable only %s, hide uncounted %s, max %s"):format(RollGroup(raid), row[1],
				ShowMode(row[2], raid), tostring(QualityRule("Usable", row[2], raid)),
				tostring(QualityRule("Best", row[2], raid)), tostring(QualitySetting("Max", row[2], raid))))
		end
	end
	Say(("window %s; %d card(s) on show; test %s; pinned %s"):format(
		window and (window:IsShown() and "shown" or "hidden") or "not made", #shown, tostring(testing ~= nil),
		tostring(pinned)))
	local frames = {}
	for i = 1, 10 do
		local frame = _G["GroupLootFrame" .. i]
		if frame and ns.Flag(frame:IsVisible()) then
			frames[#frames + 1] = ("%d (roll %s)"):format(i, tostring(frame.rollID))
		end
	end
	Say("game roll frames up: " .. (#frames > 0 and table.concat(frames, ", ") or "none"))
	Say(("another roll addon: %s; Fade if another addon competes %s"):format(tostring(Competitor() or "none"),
		ns.Setting("rollFade") and "on" or "off"))
	local encounters = AllEncounters()
	Say(("loot history: %d encounter(s)"):format(#encounters))
	for _, encounter in ipairs(encounters) do
		local ok, drops = pcall(History.GetSortedDropsForEncounter, encounter.encounterID)
		for _, info in ipairs(ok and type(drops) == "table" and drops or {}) do
			local key = Key(encounter.encounterID, ListID(info))
			Say(("  %s %s: %s, wanted %s%s; picks %s"):format(key, tostring(ItemText(info.itemHyperlink)),
				Done(info) and "done" or "rolling", tostring(Wanted(info)),
				dismissed[key] and ", closed by hand" or "", RollPicks(info)))
		end
	end
end

-- Whether the window is up now (the minimap button's glow).
function ns.RollCards() return cards end -- (Dev/RollLookTest.lua, Tools/offline/rolllooks.lua)
function ns.RollVisionActive()
	return window and window:IsShown() and true or false
end

-- The window closed (Show me's Stop).
function ns.CloseRollWindow()
	Close()
end

-- The Style hub's Roll Vision page changed: every card and row in its look again.
function ns.RefreshRollStyle()
	styleVersion = styleVersion + 1
	if window and window:IsShown() then
		Layout()
	end
end

-- The setting turned off: away it goes.
function ns.RefreshRollWindow()
	if ns.RollPadWatch then ns.RollPadWatch() end -- (the gamepad tooltip, below)
	if not Enabled() or (Competing() and not pinned and not testing) then
		Close()
	elseif window then
		window.placedX = nil -- (put again: under or beside the game's frames)
		window.liftHeight = nil -- (and the game's frames lifted again for Down, Layout)
	end
end

---------------------------------------------------------------------------
-- The test (button on the options page, /cine rolls test): an uncommon, a
-- rare and an epic made-up drop (the qualities group loot rolls on), with your
-- group (or made-up players) picking and rolling over a few seconds.

local FAKE = { { "Thrall", "SHAMAN" }, { "Jaina", "MAGE" }, { "Varian", "WARRIOR" }, { "Tyrande", "PRIEST" } }
local TEST_QUALITIES = { 2, 3, 4 } -- uncommon, rare, epic
local TEST_ICONS = { [2] = 132662, [3] = 135274, [4] = 133434 } -- a ring, a sword, a necklace: stand-ins
local TEST_COLORS = { [2] = "ff1eff00", [3] = "ff0070dd", [4] = "ffa335ee" }

-- Something of this quality you're wearing or carrying (real, to hover), else a stand-in.
local function FakeItem(quality)
	for slot = 1, 19 do
		local link = GetInventoryItemLink("player", slot)
		if type(link) == "string" and not Secret(link) and GetInventoryItemQuality("player", slot) == quality then
			return link
		end
	end
	local Container = C_Container
	if Container and Container.GetContainerItemInfo then
		for bag = 0, NUM_BAG_SLOTS or 4 do
			for slot = 1, tonumber(Container.GetContainerNumSlots(bag)) or 0 do
				local info = Container.GetContainerItemInfo(bag, slot)
				if info and info.quality == quality and type(info.hyperlink) == "string"
						and not Secret(info.hyperlink) and info.hyperlink:find("|Hitem:") then
					return info.hyperlink
				end
			end
		end
	end
	local name = _G["ITEM_QUALITY" .. quality .. "_DESC"]
	local text = name and L["%s test item"]:format(name) or L["Test item"]
	return "|c" .. TEST_COLORS[quality] .. "|Hitem:0|h[" .. text .. "]|h|r", TEST_ICONS[quality]
end

-- Your group (made-up players to make five), and you last: the others' picks
-- come in while you're still to choose, as they often do.
local function FakePlayers()
	local players = {}
	for i = 1, 4 do
		local unit = "party" .. i
		if UnitExists(unit) then
			players[#players + 1] = { name = UnitName(unit), class = select(2, UnitClass(unit)) }
		end
	end
	for _, fake in ipairs(FAKE) do
		if #players >= 4 then
			break
		end
		players[#players + 1] = { name = fake[1], class = fake[2] }
	end
	players[#players + 1] = { name = UnitName("player"), class = select(2, UnitClass("player")), isSelf = true }
	return players
end

-- force: with the window's switch off too (Customize's Show me).
function ns.TestRollWindow(force)
	if not force and not Enabled() then
		ns.Print(L["Turn on the loot roll window first."])
		return
	end
	local run = {}
	testing = run
	pinned = held ~= nil
	wipe(shown)
	local players = FakePlayers()
	local choices = { { GREED, PASS, GREED, PASS, GREED }, { GREED, NEED, PASS, NEED_OFF, GREED },
		{ NEED, TRANSMOG, NEED, GREED, PASS } }
	local now = GetTime()
	for d, quality in ipairs(TEST_QUALITIES) do
		-- (below the window's quality: not shown, as a real one wouldn't be)
		if ShowMode(quality) ~= "off" then
			local link, icon = FakeItem(quality)
			local info = { itemHyperlink = link, testIcon = icon, playerRollState = NO_ROLL, rollInfos = {},
				startTime = now, duration = 12, testClock = true }
			for _, player in ipairs(players) do
				info.rollInfos[#info.rollInfos + 1] = { playerName = player.name, playerClass = player.class,
					isSelf = player.isSelf, state = NO_ROLL }
			end
			table.insert(shown, 1, { key = "test" .. d, info = info, choices = choices[d] })
		end
	end
	-- (Items shown at once, as real drops are cut.)
	for i = #shown, Panels() + 1, -1 do
		shown[i] = nil
	end
	Show()
	-- One player picks every so often; then the numbers, then the winner.
	local step = 0
	local function Tick()
		if testing ~= run then
			return
		end
		step = step + 1
		local any = false
		for _, drop in ipairs(shown) do
			local roll = drop.info.rollInfos[step]
			if roll then
				roll.state = drop.choices[step] or PASS
				if roll.isSelf then
					drop.info.playerRollState = roll.state
				end
				any = true
			end
		end
		if not any then
			for _, drop in ipairs(shown) do
				local best
				for _, roll in ipairs(drop.info.rollInfos) do
					if roll.state ~= PASS then
						roll.roll = math.random(1, 100)
						-- (need beats greed whatever the numbers; then the higher number)
						if not best or ORDER[roll.state] < ORDER[best.state]
								or (ORDER[roll.state] == ORDER[best.state] and roll.roll > best.roll) then
							best = roll
						end
					end
				end
				if best then
					best.isWinner = true
					drop.info.winner = best
				else
					drop.info.allPassed = true
				end
			end
			if held == "try" then
				-- (again in a moment, till Stop)
				C_Timer.After(4, function()
					if testing == run and held == "try" then ns.TestRollWindow(true) end
				end)
			else
				testing = nil -- (it closes as real ones do)
			end
			Layout()
			return
		end
		Layout()
		C_Timer.After(1.2, Tick)
	end
	if held == "move" then -- (still: a few picks in, so it looks like a roll)
		for _, drop in ipairs(shown) do
			for i = 1, 3 do
				local roll = drop.info.rollInfos[i]
				if roll then
					roll.state = drop.choices[i] or PASS
					if roll.isSelf then drop.info.playerRollState = roll.state end
				end
			end
			drop.info.duration, drop.info.testClock = 3600, true
		end
		Layout()
		return
	end
	C_Timer.After(1.2, Tick)
end

---------------------------------------------------------------------------
-- Roll Vision's page: Try it and Move, the sample drops on the real screen
-- over the settings, staying till stopped. Move also comes with the game's
-- Edit Mode. Nothing runs while neither is on.
do
	local bar, outline, done
	local SIDES = { { "left", L["Left"], 52 }, { "down", L["Below"], 58 }, { "right", L["Right"], 52 },
		{ "separate", L["Anywhere"], 72 } }

	local GOLD, GREEN = { 1, 0.83, 0.42, 1 }, { 0.18, 0.49, 0.24, 1 }
	local CLEAR = { 0, 0, 0, 0 }

	local function Paint()
		if not bar then return end
		local place = ns.Setting("rollPlace")
		for _, button in ipairs(bar.sides) do
			local on = button.value == place
			-- (shown or hidden, never a clear color: run q9a73, a piece painted while the pill was
			-- hidden kept its old alpha, so the pick had gold lines and no fill, the rest a black box)
			if on then
				ns.RoundBox(button, GOLD, GOLD, 6)
				button.words:SetTextColor(0.1, 0.08, 0.03)
			else
				ns.HideThemeSlice(button)
				button.words:SetTextColor(0.78, 0.76, 0.68)
			end
		end
	end

	local function SetSide(value)
		local was = ns.Setting("rollPlace")
		if value == "separate" and was ~= "separate" then
			ns.RollDockToggle() -- (kept where it is, to drag from there)
		else
			ns.db.rollPlace = value
			if window then
				window.placedX = nil
				Place()
				Layout()
			end
			if ns.RefreshOptions then ns.RefreshOptions() end
		end
		Paint()
	end

	MoveBar = function(editMode)
		if not bar then
			-- (The controls ride on the cards' outline, one rounded pill: it moves
			-- with them, and nothing sits at the bottom of the screen.)
			outline = CreateFrame("Frame", nil, window)
			outline:SetPoint("TOPLEFT", window, "TOPLEFT", -8, 8)
			outline:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", 8, -8)
			ns.RoundBox(outline, CLEAR, { 0.31, 0.71, 1, 1 }, 8)
			bar = CreateFrame("Frame", "CinematicRollsMove", outline)
			bar:SetFrameLevel(outline:GetFrameLevel() + 30)
			bar:EnableMouse(true)
			bar:SetHeight(28)
			bar:SetPoint("BOTTOMLEFT", outline, "TOPLEFT", 0, 3)
			ns.RoundBox(bar, { 0.08, 0.07, 0.05, 0.96 }, { 0.31, 0.71, 1, 1 }, 8)
			bar.sides = {}
			local x = 3
			for i, side in ipairs(SIDES) do
				local button = CreateFrame("Button", nil, bar)
				button:SetSize(side[3], 22)
				button:SetPoint("LEFT", bar, "LEFT", x, 0)
				x = x + side[3] + 2
				button.words = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
				button.words:SetPoint("CENTER", 0, 1)
				button.words:SetText(side[2])
				local glow = button:CreateTexture(nil, "HIGHLIGHT")
				glow:SetAllPoints()
				glow:SetColorTexture(1, 1, 1, 0.08)
				button.value = side[1]
				button:SetScript("OnClick", function(self) SetSide(self.value) end)
				bar.sides[i] = button
			end
			bar.bodyWidth = x + 1
			done = CreateFrame("Button", nil, bar)
			done:SetSize(56, 22)
			done:SetPoint("RIGHT", bar, "RIGHT", -3, 0)
			ns.RoundBox(done, GREEN, GREEN, 6)
			done.words = done:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
			done.words:SetPoint("CENTER", 0, 1)
			done.words:SetText(L["Done"])
			local doneGlow = done:CreateTexture(nil, "HIGHLIGHT")
			doneGlow:SetAllPoints()
			doneGlow:SetColorTexture(1, 1, 1, 0.1)
			done:SetScript("OnClick", function() Close() end)
			bar.done, bar.outline = done, outline

			local tag = outline:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
			tag:SetPoint("LEFT", bar, "RIGHT", 8, 0)
			tag:SetTextColor(0.31, 0.71, 1)
			outline.tag = tag
		end
		-- (Edit Mode closes it itself: no Done.)
		done:SetShown(not editMode)
		bar:SetWidth(bar.bodyWidth + (editMode and 2 or 62))
		outline.tag:SetText(editMode and ns.EditModeName(L["Drag me"]) or L["Drag me"])
		bar:Show()
		outline:Show()
		Paint()
	end

	EndHeld = function()
		if not held then return end
		held, pinned = nil, false
		if bar then
			bar:Hide()
			outline:Hide()
		end
		if window then window:SetFrameStrata("MEDIUM") end
		if ns.RefreshOptions then ns.RefreshOptions() end
	end

	local function Hold(how, editMode)
		if not Enabled() then
			ns.Print(L["Turn on the loot roll window first."])
			return
		end
		EndHeld()
		held = how
		ns.TestRollWindow(true)
		if not (window and window:IsShown()) then return EndHeld() end
		window:SetFrameStrata(editMode and "HIGH" or "FULLSCREEN_DIALOG")
		if how == "move" then MoveBar(editMode) end
		if ns.RefreshOptions then ns.RefreshOptions() end
	end

	function ns.RollHeld() return held end
	-- (Each button stops what it started.)
	function ns.RollTry()
		if held == "try" then return Close() end
		Hold("try")
	end
	function ns.RollMove()
		if held == "move" then return Close() end
		Hold("move")
	end

	if ns.OnEditMode then
		ns.OnEditMode(function()
			if Enabled() and not (ns.db and ns.db.rollFade and Competing()) then Hold("move", true) end
		end, function()
			if held == "move" then Close() end
		end)
	end
end

---------------------------------------------------------------------------
-- The Style hub's Roll Vision page's preview: two cards on parent, drawn as
-- the window draws them, over the scene the Letterbox page's preview has: a
-- drop won (the numbers in, the winner at the top) and one still being picked
-- on, its time running out and round again. Everyone listed. Gives the
-- holder; :Refresh() draws them again (the page's settings changed).

function ns.MakeRollPreview(parent, width, shift)
	local holder = CreateFrame("Frame", nil, parent)
	holder:SetSize(width, 200)
	if holder.SetClipsChildren then holder:SetClipsChildren(true) end
	local function Roll(i, state, number, winner)
		local fake = FAKE[i]
		return { playerName = fake[1], playerClass = fake[2], state = state, roll = number, isWinner = winner }
	end
	local wonLink, wonIcon = FakeItem(4)
	local won = Roll(1, NEED, 87, true)
	local drops = {
		{ key = "preview1", instant = true, expanded = true, info = { itemHyperlink = wonLink, testIcon = wonIcon,
			winner = won, rollInfos = { won, Roll(2, GREED, 42), Roll(3, TRANSMOG, 15), Roll(4, PASS) } } },
	} -- (one card: the user, 2026-12-21, "just one item is fine")
	local previewCards = {}
	for i in ipairs(drops) do
		previewCards[i] = NewCard(i, holder)
	end
	function holder:Refresh()
		local y = -12
		for i, drop in ipairs(drops) do
			-- (the second's time runs round)
			local info = drop.info
			if info.testClock and GetTime() - info.startTime > info.duration then
				info.startTime = GetTime()
			end
			local card = previewCards[i]
			card:ClearAllPoints()
			card:SetPoint("TOP", holder, "TOP", shift or 0, y)
			card:SetHeight(FillCard(card, drop))
			y = y - card:GetHeight() - GAP
		end
		if self:GetHeight() ~= -y + 6 then self:SetHeight(-y + 6) end
	end
	local since = 0
	ns.SetOnUpdate(holder, function(self, delta)
		since = since + delta
		if since >= 0.1 then -- (the dots and the time bar, as the window's)
			since = 0
			self:Refresh()
		end
	end)
	return holder
end

-- The Style tab's two looks, each a small picture: a won drop drawn Classic or
-- Plain whichever is picked (forced). Drawn as the page refreshes, never per
-- frame. A click picks it.
function ns.MakeRollStyleTile(parent, kind, text)
	local tile = CreateFrame("Button", nil, parent)
	tile:SetSize(250, 112)
	local name = tile:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	name:SetPoint("BOTTOM", 0, 8)
	name:SetText(text)
	local glow = tile:CreateTexture(nil, "HIGHLIGHT")
	glow:SetAllPoints()
	glow:SetColorTexture(1, 1, 1, 0.05)
	local holder = CreateFrame("Frame", nil, tile)
	holder:SetScale(0.62)
	holder:SetSize(1, 1)
	holder:SetPoint("TOP", tile, "TOP", 0, -10)
	local link, icon = FakeItem(4)
	local fake, other = FAKE[1], FAKE[2]
	local won = { playerName = fake[1], playerClass = fake[2], state = NEED, roll = 87, isWinner = true }
	local drop = { key = "tile" .. kind, instant = true, expanded = true, info = { itemHyperlink = link,
		testIcon = icon, winner = won,
		rollInfos = { won, { playerName = other[1], playerClass = other[2], state = GREED, roll = 42 } } } }
	local card
	function tile:Draw(picked)
		forced = kind
		card = card or NewCard(9, holder)
		card:EnableMouse(false)
		card.hover:EnableMouse(false)
		card:ClearAllPoints()
		card:SetPoint("TOP", holder, "TOP", 0, 0)
		card:SetHeight(FillCard(card, drop))
		card.close:Hide() -- (a picture to click, not a card to shut)
		forced = nil
		self.picked = picked and true or false
		if ns.RoundBox then
			ns.RoundBox(self, { 0.14, 0.14, 0.16, 1 }, picked and { 1, 0.82, 0.33, 1 } or { 1, 1, 1, 0.07 }, 10)
		end
	end
	tile.kind = kind
	return tile
end

---------------------------------------------------------------------------
-- Roll Vision page's preview (the user, 2026-12-11: a live "what it does"
-- on each Vision's main tab, HealVisionFrames.lua's ns.MakeVisionPreview):
-- four made-up drops, one for each row of the "Which items" grid, rolled on
-- by the group of the grid's tab (Party/Dungeon: five, you second; Raid:
-- eight). At each pick every drop not on show is asked again as Seen asks
-- it (NewDropCall, its row's Show, Usable, and Always show rolls I need),
-- added newest first and cut to Items shown at once (Panels); each card is
-- filled by the window's own FillCard (Max Players, Hide Uncounted, Always
-- show your roll, the lines under the players), all with the page's settings
-- and the tab's group (asking). The numbers come at once (the window's
-- reveal one by one is left out), and the cards go LINGER after the roll.
-- The cards in one column at 0.8, newest at the top as the window stacks
-- them, cut at the preview's bottom: two in full, the next peeking under
-- (0.6 in two columns couldn't be read, run qb077). get(key): the page's
-- setting. Cost: ten ticks a second while the page shows: the time bars'
-- widths and the lights set, nothing made. At each pick (about one a second)
-- and a setting changed: the calls asked and the shown cards filled by
-- FillCard, which keeps its lists (0 bytes a tick once warm, offline probe).
do
local SCALE = 0.8
local DURATION, ROLL_AT = 7, 6.5
local GONE_AT = ROLL_AT + LINGER
local LOOP = GONE_AT + 1
local QUALITIES = { 2, 3, 4, 5 } -- seen in this order: the last on top
local ROW_NAMES = { "Uncommon", "Rare", "Epic", "Legendary" } -- (QualityRow's)
local COLOR = { "ff1eff00", "ff0070dd", "ffa335ee", "ffff8000" }
local ICONS = { 132662, 135274, 133434, "Interface\\Icons\\INV_Hammer_Unique_Sulfuras" }
local PLAYERS = { { "Thrall", "SHAMAN" }, false, { "Jaina", "MAGE" }, { "Varian", "WARRIOR" }, { "Tyrande", "PRIEST" },
	{ "Anduin", "PRIEST" }, { "Malfurion", "DRUID" }, { "Sylvanas", "HUNTER" } } -- (false: you)
local GROUP_SIZE = { Party = 5, Raid = 8 }
-- Each player's pick on each drop, in the group's order (false: not on it).
local PICKS = {
	{ GREED, NEED, PASS, GREED, PASS, GREED, PASS, GREED },        -- Uncommon: you roll Need
	{ NEED, GREED, NEED_OFF, GREED, TRANSMOG, NEED, GREED, PASS }, -- Rare: others need, you greed
	{ GREED, false, NEED, PASS, GREED, NEED, TRANSMOG, GREED },    -- Epic: one you can't use, not yours to roll on
	{ PASS, NEED, GREED, NEED, PASS, GREED, NEED, PASS },          -- Legendary: you need it too
}
local NUMBERS = { 87, 42, 15, 63, 71, 29, 94, 8 }
local RULES = { "Show", "Usable", "Best", "Max" }

-- One group's drops and the moments something happens: the start, each
-- pick, the roll, the cards going.
local function Scene(group, you)
	local n = GROUP_SIZE[group]
	local scene = { drops = {}, times = { 0 } }
	for k = 1, n do scene.times[k + 1] = 0.6 + 0.7 * (k - 1) end
	scene.times[n + 2], scene.times[n + 3] = ROLL_AT, GONE_AT
	for d, quality in ipairs(QUALITIES) do
		local name = _G["ITEM_QUALITY" .. quality .. "_DESC"]
		local link = "|c" .. COLOR[d] .. "|Hitem:0|h[" .. (name and L["%s test item"]:format(name) or L["Test item"]) .. "]|h|r"
		TEST_QUALITY[link] = quality
		local info = { itemHyperlink = link, testIcon = ICONS[d], testClock = true, startTime = 0, duration = DURATION,
			rollInfos = {}, testUnusable = d == 3 or nil }
		local drop = { key = "rollpreview" .. d, instant = true, info = info, row = ROW_NAMES[d], quality = quality, d = d }
		local best
		for k = 1, n do
			local pick = PICKS[d][k]
			if pick then
				local player = PLAYERS[k] or you
				local roll = { playerName = player[1], playerClass = player[2], isSelf = not PLAYERS[k] or nil,
					state = NO_ROLL, pick = pick, pickAt = scene.times[k + 1], number = NUMBERS[(k + d) % 8 + 1] }
				info.rollInfos[#info.rollInfos + 1] = roll
				if roll.isSelf then drop.selfRoll = roll end
				-- (need beats greed whatever the numbers; then the higher number: the test's)
				if pick ~= PASS and (not best or ORDER[pick] < ORDER[best.pick]
					or (ORDER[pick] == ORDER[best.pick] and roll.number > best.number)) then
					best = roll
				end
			end
		end
		drop.winnerRoll = best
		scene.drops[d] = drop
	end
	return scene
end

-- Every pick as it is t seconds in.
local function At(scene, t)
	local rolled = t >= ROLL_AT
	for _, drop in ipairs(scene.drops) do
		local info = drop.info
		for _, roll in ipairs(info.rollInfos) do
			roll.state = t >= roll.pickAt and roll.pick or NO_ROLL
			roll.roll = rolled and roll.state ~= PASS and roll.number or nil
			roll.isWinner = rolled and roll == drop.winnerRoll or nil
		end
		info.winner = rolled and drop.winnerRoll or nil
		info.allPassed = rolled and not drop.winnerRoll or nil
		info.playerRollState = drop.selfRoll and drop.selfRoll.state or nil
	end
end

function ns.MakeRollVisionPreview(parent, get)
	local WIDTH_ON_STAGE = CARD_W
	-- (The menu mock's: the cards, Try it and Move beside them, both centered.)
	local WIDE, TALL, GAP_X = 540, 160, 30 -- (one card tall)
	local left = math.floor((WIDE - CARD_W * SCALE - GAP_X - 96) / 2)
	local textLeft = 10 + math.ceil(WIDTH_ON_STAGE * SCALE) + 14
	local you = { UnitName("player") or L["You"], select(2, UnitClass("player")) }
	local scenes = { Party = Scene("Party", you), Raid = Scene("Raid", you) }
	local keys = { "rollMaxPanels", "rollShowSelf", "rollAlwaysNeed", "rollFooterParty", "rollFooterRaid" }
	for _, group in ipairs({ "Party", "Raid" }) do
		for _, row in ipairs(ROW_NAMES) do
			for _, rule in ipairs(RULES) do keys[#keys + 1] = "roll" .. rule .. group .. row end
		end
	end
	-- (What a row or a cell of the grid covers: its id, the row's name or
	-- "Rare:Best", Options.lua's.)
	local IDS = {}
	for d, row in ipairs(ROW_NAMES) do
		IDS[row] = { d = d }
		for _, rule in ipairs(RULES) do IDS[row .. ":" .. rule] = { d = d, rule = rule } end
	end
	local set, last = nil, {}
	local scene, T, phase, dirty = scenes.Party, 0, 0, true
	local list = {} -- the drops on show, newest first (the window's shown)
	local ctx = { Get = function(key) return set[key] end, raid = false }
	local board, cards = nil, {}

	-- Seen, for each drop not on show (one on show is only refreshed).
	local function SeenAll()
		for _, drop in ipairs(scene.drops) do
			if not drop.on then
				local call = NewDropCall(drop.info, drop.waitingFor)
				drop.call = call
				if call == "wait" then
					drop.waitingFor = true
				elseif call ~= "off" then
					drop.waitingFor = nil
				end
				if call == "add" then
					drop.on = true
					table.insert(list, 1, drop)
					for i = #list, Panels() + 1, -1 do
						list[i].on, list[i].call = nil, "cut"
						list[i] = nil
					end
				end
			end
		end
	end
	local function Event(e)
		At(scene, scene.times[e])
		if scene.times[e] >= GONE_AT then -- (settled LINGER ago: each goes)
			for i = #list, 1, -1 do
				list[i].on, list[i].call = nil, "gone"
				list[i] = nil
			end
		else
			SeenAll()
		end
	end
	local function PhaseAt(t)
		local count = 0
		for _, at in ipairs(scene.times) do
			if at <= t then count = count + 1 end
		end
		return count
	end
	-- The decisions up to now: all again (a setting changed, the tab, round
	-- again) or the new moments since the last.
	local function Run(from, to)
		if from == 0 then
			wipe(list)
			for _, drop in ipairs(scene.drops) do drop.on, drop.waitingFor, drop.call = nil, nil, nil end
		end
		for e = from + 1, to do Event(e) end
	end
	-- (How far the cards are slid up: the card pointed at shown whole. Run
	-- qf22c's shot: Rare's card lit at the board's foot, its title only.)
	local shift = 0
	local function Fill()
		local y = 0
		for i, card in ipairs(cards) do
			local drop = list[i]
			if drop then
				drop.info.startTime = GetTime() - T -- (TimeGone: its time as the scene's)
				if drop.reveal then wipe(drop.reveal) end
				card.y = y
				card:ClearAllPoints()
				card:SetPoint("TOPLEFT", board, "TOPLEFT", 0, y + shift)
				card:SetHeight(FillCard(card, drop))
				y = y - card:GetHeight() - GAP
				card.drop = drop
				card:Show()
			else
				card.drop = nil
				card:Hide()
			end
		end
	end
	local function Decide()
		local now = PhaseAt(T)
		if dirty or now < phase then
			dirty = false
			Run(0, now)
		elseif now > phase then
			Run(phase, now)
		else
			return false
		end
		phase = now
		Fill()
		return true
	end
	local function Covers(card, hover)
		local drop = card.drop
		if not (drop and hover) then return false end
		local info = IDS[hover]
		if info then return info.d == drop.d end
		if hover == "panels" then return true end
		if hover == "self" then return drop.selfRoll ~= nil end
		if hover == "need" then return drop.selfRoll ~= nil and (drop.selfRoll.pick == NEED or drop.selfRoll.pick == NEED_OFF) end
		if hover == "footer" then return card.passed:IsShown() end
		return false
	end

	local shownN = -1
	local p = ns.MakeVisionPreview(parent, get, {
		width = WIDE, height = TALL, textLeft = textLeft, keys = keys,
		Step = function(_, dt)
			T = T + dt
			if T >= LOOP then T = T - LOOP end
		end,
		OnRead = function()
			for _, key in ipairs(keys) do
				if last[key] ~= set[key] then
					last[key] = set[key]
					dirty = true
				end
			end
		end,
		OnMode = function(_, mode)
			scene = scenes[mode] or scenes.Party
			ctx.raid = mode == "Raid"
			dirty = true
		end,
		Paint = function(self)
			asking = ctx
			local ok, err = pcall(Decide)
			asking = nil
			if not ok then geterrorhandler()(err) end
			local left = 1 - math.min(T / DURATION, 1)
			local want, room = 0, board:GetHeight()
			for _, card in ipairs(cards) do
				if card.drop and card.bar:IsShown() then Drain(card, left) end
				local lit = Covers(card, self.hover)
				ns.VisionPreviewLight(card.light, lit)
				-- (The first card lit, if its foot is past the board's: slid up to show it.)
				if lit and want == 0 and card.y then
					local foot = card:GetHeight() - card.y
					if foot > room then want = math.min(foot - room, -card.y) end
				end
			end
			if want ~= shift then
				shift = want
				for _, card in ipairs(cards) do
					if card.drop and card.y then card:SetPoint("TOPLEFT", board, "TOPLEFT", 0, card.y + shift) end
				end
			end
			-- (No half cards: one that doesn't fit whole waits.)
			for _, card in ipairs(cards) do
				if card.drop and card.y then
					local top = -card.y - shift
					-- (The one at the top always: the board is one card tall now.)
				card:SetShown(top >= -0.5 and (top <= 0.5 or top + card:GetHeight() <= room + 1))
				end
			end
			-- (Try it and Move: off with the page, "Stop" on the one running.)
			local on, running = get("rollWindow") and true or false, ns.RollHeld and ns.RollHeld()
			if self.buttons[2] and (on ~= self.buttonsOn or running ~= self.buttonsRunning) then
				self.buttonsOn, self.buttonsRunning = on, running
				local move, try = self.buttons[1], self.buttons[2]
				move:SetEnabled(on)
				try:SetEnabled(on)
				move:SetText(running == "move" and L["Stop"] or L["Move"])
				try:SetText(running == "try" and L["Stop"] or L["Try it"])
			end
			if #list ~= shownN then
				shownN = #list
				self:SetStatus(L["%d of 4 drops have a card"]:format(shownN))
			end
		end,
		-- (No words: what a setting does shows on the cards, lit and there or not.)
		Explain = function() return "" end,
	})
	set = p.set
	-- (The mock's preview: a rounded ground, big Try it and Move, no words and
	-- no Pause.)
	p.back:SetAlpha(0)
	ns.RollHeroBack(p)
	p.pauseButton:Hide()
	p.say:Hide()
	p.status:SetAlpha(0)
	p.status:Hide() -- (its words sat over Move once the board was one card tall: run q9588)
	local try, move = ns.RollHeroButtons(p, left + math.ceil(CARD_W * SCALE) + GAP_X)
	p.buttons[1], p.buttons[2] = move, try
	board = CreateFrame("Frame", nil, p.stage)
	board:SetScale(SCALE)
	board:SetPoint("TOPLEFT", p.stage, "TOPLEFT", left / SCALE, -12 / SCALE)
	board:SetSize(WIDTH_ON_STAGE, (p:GetHeight() - 24) / SCALE)
	if board.SetClipsChildren then board:SetClipsChildren(true) end
	for i = 1, #QUALITIES do
		local card = NewCard(i, board)
		card:EnableMouse(false)
		card.hover:EnableMouse(false)
		card.light = ns.VisionPreviewOutline(card)
		card:Hide()
		cards[i] = card
	end

	-- (The test's: Dev/HealAurasTest.lua's vispreview, ROLL.)
	function p:SetTime(t)
		T, dirty = t, true
		self:Refresh()
	end
	function p:Time() return T end
	function p:Shown() return #list end
	-- A row's drop: its card (nil: none), its last call, its quality as the window reads it.
	function p:Drop(row)
		for d, name in ipairs(ROW_NAMES) do
			if name == row then
				local drop = scene.drops[d]
				for i, card in ipairs(cards) do
					if list[i] == drop then return card, drop.call, ItemQuality(drop.info.itemHyperlink) end
				end
				return nil, drop.call, ItemQuality(drop.info.itemHyperlink)
			end
		end
	end
	-- The players a card lists (its rows shown), and whether one named name is among them.
	function p:Listed(card, name)
		local count, found = 0, false
		for _, row in ipairs(card and card.rows or {}) do
			if row:IsShown() then
				count = count + 1
				local text = row.name:GetText()
				if name and text and text:find(name, 1, true) then found = true end
			end
		end
		return count, found
	end
	function p:You() return you[1] end
	function p:Lit()
		for _, card in ipairs(cards) do
			if card.light.on then return true end
		end
		return false
	end
	return p
end
end

---------------------------------------------------------------------------
-- Forever's gamepad UI: the game lists rolls in GamepadGroupLootRollFrame
-- (top left) and never shows the item's tooltip there, nor can the controller
-- reach Roll Vision's cards. So while that list is up, the item it has picked
-- (its own waitingRolls[selectedRollIndex]) shows in a tooltip of ours beside
-- it. Only reads: no hook on the list, no call into the gamepad code (feeding
-- that list from addon code got SetPreferredGamepadInteractTarget forbidden,
-- /cine debug padroll run qeac0). Polled from a frame of ours, 5 times a second.

local padTip, padRoll
local padWatch = CreateFrame("Frame")

local function PadUI()
	return _G.InputUtil and _G.InputUtil.IsGamepadUIEnabled and _G.InputUtil.IsGamepadUIEnabled() == true or false
end

-- The roll the game's gamepad list has picked, and its item link; or nil.
function ns.RollPadPick()
	local list = _G.GamepadGroupLootRollFrame
	if not (list and ns.Flag(list:IsShown())) then return nil end
	local rolls, index = list.waitingRolls, list.selectedRollIndex
	if type(rolls) ~= "table" then return nil end
	local roll = rolls[type(index) == "number" and index or 1]
	local id = type(roll) == "table" and roll.rollID
	if not id then return nil end
	local ok, link = pcall(_G.GetLootRollItemLink, id)
	if ok and type(link) == "string" and not Secret(link) then
		return id, link
	end
	return id
end

local function PadTipHide()
	padRoll = nil
	if padTip then padTip:Hide() end
end

local function PadTipUpdate()
	local id, link = ns.RollPadPick()
	if not (id and link) then
		PadTipHide()
		return
	end
	if id == padRoll and padTip:IsShown() then return end
	padRoll = id
	local list = _G.GamepadGroupLootRollFrame
	padTip = padTip or CreateFrame("GameTooltip", "CinematicRollPadTip", UIParent, "GameTooltipTemplate")
	padTip:SetOwner(list, "ANCHOR_NONE")
	padTip:ClearAllPoints()
	padTip:SetPoint("TOPLEFT", list, "TOPRIGHT", 8, 0)
	padTip:SetHyperlink(link)
	padTip:Show()
end
ns.RollPadTipUpdate = PadTipUpdate -- (/cine debug padroll)
function ns.RollPadTipShown() return padTip ~= nil and padTip:IsShown() and padRoll end

-- (Only on a client with that list and the gamepad UI on at load: turning
-- the gamepad UI on or off reloads the UI, rule
-- forever.gamepad.interface-style-reloads-ui. And only with Roll Vision on:
-- off, no loop at all, ns.RefreshRollWindow starts or stops it.)
local padSince = 0
local padOn = false
local function PadTick(_, delta)
	padSince = padSince + delta
	if padSince < 0.2 then return end
	padSince = 0
	if not Enabled() then ns.RollPadWatch() return end -- (off some other way: a profile switch)
	PadTipUpdate()
end
local function PadWatch()
	local want = Enabled() and _G.GamepadGroupLootRollFrame ~= nil and PadUI()
	if want == padOn then return end
	padOn = want
	if want then
		ns.SetOnUpdate(padWatch, PadTick)
	else
		ns.SetOnUpdate(padWatch, nil)
		PadTipHide()
	end
end
ns.RollPadWatch = PadWatch
function ns.RollPadWatching() return padOn end -- (/cine debug padroll)
PadWatch()
-- (Again at login: the files load before the game has set its gamepad UI up,
-- so the check at load can come too early.)
padWatch:RegisterEvent("PLAYER_ENTERING_WORLD")
padWatch:SetScript("OnEvent", function() PadWatch() end)
end) -- (ns.Module "visions")
