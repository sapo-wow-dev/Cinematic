-- Bars faded out don't count (fix card Tools/audits/2026-12-10-bars-faded-dont-count.md):
-- the shared bar rule (ns.BottomBarsTop, AddonSupport.lua) counts a bottom
-- bar that's shown and seen; a bar faded out (CineMode's fade, its own
-- parent's, below 0.05) is shown but not seen, and a window over it isn't
-- lifted. The audit kit's matrix (Tools/offline/matrix.lua), one load per client:
--   python -I Tools/offline/run.py Tools/offline/barsfadedmatrix.lua forever < /dev/null
--   python -I Tools/audit.py diff Tools/offline/barsfadedmatrix.lua forever --base <ref>
-- On the style lab's real-layout stand-in (1920 x 1080 UI units), Main 12-56
-- and Bottom left 60-104 across the middle, children of one holder:
--   alpha   full (1), half (0.5), low (0.03: a fade's last frames), faded
--           (0), parent (the holder at 0, the bars at 1), hidden (the
--           holder hidden), secret (a secret alpha: can't be read, counts)
--   window  top          ns.BottomBarsTop under the middle: the bars' top
--           quest-list   a stand-in for Quest Talk's list (TOP at 0.46 of the
--                        height, 520 tall) through ns.KeepAboveBars
--           quest-card   a bubble at its Home (top 300) with a 300-tall card
--                        under it, through ns.KeepAboveBars(bubble, nil, card)
--           rolls        the game's roll holder at the game's spot with the
--                        bars moved in Edit Mode (35: the game counts none),
--                        Quality of life's lift (CenterPanels' SetPoint hook)
--           subtitle     a card in the subtitle style on a 1366 x 768 UI
--                        (ns.PlayCard; its 0.16 of the height sits on the bars)
-- Each cell: "top N" (the bars' top), "lifted" (moved up clear of the bars),
-- or "stays" (left where it was placed).

local client = arg and arg[1] or "forever"
local F = dofile("Tools/style-lab/frames.lua")
local UI_W, UI_H = 1920, 1080
local SECRET = 0.777 -- (the stand-in's secret alpha: issecretvalue says so)
local holder, bars, box, roll = nil, {}, nil, nil

local function Install(w)
	F.Install(w)
	-- luacheck: push ignore 111 112 113 121 122
	CinematicDB = { loadQoL = true }
	InCombatLockdown = function() return false end
	IsMouseButtonDown = function() return false end
	GetUIPanel = GetUIPanel or function() return nil end
	C_Timer.After = function(_, fn) fn() end
	issecretvalue = function(value) return value == SECRET end
	-- luacheck: pop
	holder = CreateFrame("Frame", "BarsFadedHolder", UIParent)
	holder:SetAllPoints(UIParent)
	bars.MainActionBar = CreateFrame("Frame", "MainActionBar", holder)
	bars.MultiBarBottomLeft = CreateFrame("Frame", "MultiBarBottomLeft", holder)
	bars.MainActionBar:SetSize(540, 44)
	bars.MainActionBar:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 12)
	bars.MultiBarBottomLeft:SetSize(540, 44)
	bars.MultiBarBottomLeft:SetPoint("BOTTOM", bars.MainActionBar, "TOP", 0, 4)
	box = CreateFrame("Frame", "GroupLootContainer", UIParent)
	box:SetSize(256, 60)
	box:Hide()
	roll = CreateFrame("Frame", "GroupLootFrame1", box)
	roll:SetSize(256, 60)
	roll:SetPoint("BOTTOM", box, "BOTTOM", 0, 0)
	roll:Show()
end

local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
local db = ns.db

local function Fade(alpha)
	holder:Show()
	holder:SetAlpha(1)
	local barAlpha = 1
	if alpha == "half" then barAlpha = 0.5
	elseif alpha == "low" then barAlpha = 0.03
	elseif alpha == "faded" then barAlpha = 0
	elseif alpha == "secret" then barAlpha = SECRET
	elseif alpha == "parent" then holder:SetAlpha(0)
	elseif alpha == "hidden" then holder:Hide() end
	for _, bar in pairs(bars) do bar:SetAlpha(barAlpha) end
end

local function Bottom(frame)
	local _, b = F.Rect(frame)
	return b
end

local standIn
local function Quest(c)
	standIn = standIn or CreateFrame("Frame", nil, UIParent)
	local card = standIn.card or CreateFrame("Frame", nil, standIn)
	standIn.card = card
	standIn:ClearAllPoints()
	if c.window == "quest-list" then
		standIn:SetSize(440, 520)
		standIn:SetPoint("TOP", UIParent, "BOTTOM", 0, UI_H * 0.46)
		card:Hide()
		ns.KeepAboveBars(standIn)
		return ("bottom %d"):format(math.floor(Bottom(standIn) + 0.5))
	end
	standIn:SetSize(440, 120)
	standIn:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 700, 300)
	card:SetSize(440, 300)
	card:ClearAllPoints()
	card:SetPoint("TOP", standIn, "BOTTOM", 0, -12)
	card:Show()
	ns.KeepAboveBars(standIn, nil, card)
	return ("bottom %d"):format(math.floor(Bottom(card) + 0.5))
end

local function Rolls()
	db.dragPanels, db.handleQuality, db.centerPanels = false, false, false
	db.panelSpots, db.rollSpot, db.rollWindow = nil, nil, false
	box:Show()
	box:ClearAllPoints()
	box:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 35) -- (the game's spot: the hook places it again)
	local bottom = Bottom(box)
	box:Hide()
	return bottom > 35.5 and "lifted" or "stays"
end

local cardFrame
local function Subtitle()
	F.SetUISize(1366, 768)
	cardFrame = cardFrame or CreateFrame("Frame", nil, UIParent)
	cardFrame:SetAllPoints(UIParent)
	local look = setmetatable({ combatPlace = "screen", combatStyle = "subtitle", combatOffsetX = 0, combatOffsetY = 0,
		combatAnim = "fade" }, { __index = ns.CardLook("zone") })
	ns.PlayCard(cardFrame, look, UIParent:GetWidth(), UIParent:GetHeight(), 1, { name = "Goldshire", sub = "Elwynn Forest" })
	local text = Bottom(cardFrame.cue.text)
	local unlifted = UIParent:GetHeight() * 0.16 -- (where the card's style puts it, before any lift)
	if ns.ClearCard then ns.ClearCard(cardFrame) end
	F.SetUISize(UI_W, UI_H)
	return text > unlifted + 20 and "lifted" or "stays"
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "bars-faded",
	fixed = { client = client },
	dims = {
		{ "alpha", { "full", "half", "low", "faded", "parent", "hidden", "secret" } },
		{ "window", { "top", "quest-list", "quest-card", "rolls", "subtitle" } },
	},
	cell = function(c)
		Fade(c.alpha)
		if c.window == "top" then
			local top = ns.BottomBarsTop(UI_W / 2 - 100, UI_W / 2 + 100)
			return top and ("top %d"):format(math.floor(top + 0.5)) or "none"
		end
		if c.window == "rolls" then return Rolls() end
		if c.window == "subtitle" then return Subtitle() end
		return Quest(c)
	end,
	pins = {
		-- (Faded out, parent faded, hidden: no bars under it, nothing lifts
		-- over them; Quest Talk's stand-ins, past the screen's bottom, only
		-- come up onto it.)
		{ "", "stays" },
		{ "window=top", "none" },
		{ "window=quest-list", "bottom 0" }, { "window=quest-card", "bottom 0" },
		-- (Seen, even half: they count. A secret alpha can't be read: counts, as before.)
		{ "alpha=full", "lifted" }, { "alpha=half", "lifted" }, { "alpha=secret", "lifted" },
		{ "alpha=full window=top", "top 104" }, { "alpha=half window=top", "top 104" },
		{ "alpha=secret window=top", "top 104" },
		{ "alpha=full window=quest-list", "bottom 119" }, { "alpha=half window=quest-list", "bottom 119" },
		{ "alpha=secret window=quest-list", "bottom 119" },
		{ "alpha=full window=quest-card", "bottom 119" }, { "alpha=half window=quest-card", "bottom 119" },
		{ "alpha=secret window=quest-card", "bottom 119" },
	},
})
