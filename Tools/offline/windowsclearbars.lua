-- Windows clear of the bars (plan Tools/features/windows-clear-bars.md, fix
-- card Tools/audits/2026-12-10-windows-clear-bars.md): every window Cinematic
-- places itself near the bottom of the screen, against every bar layout,
-- ends clear of the bottom action bars and on the screen. The audit kit's
-- matrix (Tools/offline/matrix.lua), one load per client:
--   python -I Tools/offline/run.py Tools/offline/windowsclearbars.lua forever [qol|noqol] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/windowsclearbars.lua forever qol --base <ref>
-- qol (the default): Quality of life loaded, its roll lift (CenterPanels)
-- moves the game's rolls and Roll Vision's panels with them; noqol: left
-- out (loadQoL), Roll Vision keeps itself clear (the shared rule).
-- On the style lab's real-layout stand-in (1920 x 1080 UI units), the bars
-- are stand-ins at each layout's spot:
--   default  Main 12-56, Bottom left 60-104 across the middle (the game
--            counts them: its roll holder sits 15 over them, at 119)
--   moved    the same spots, moved in Edit Mode (the game counts none: 35)
--   top      both rows at the screen's top (the game: 35)
--   side     a column up the right edge (the game: 35)
--   three    Bottom right too, 108-152 (the game counts them: 167)
--   stance   default with the stance and pet bars over Bottom left's ends,
--            108-138 (the game's holder at 119: their count unknown)
-- Windows (each placed by its own code, the outcome read back):
--   rolls-<place>  the game's roll holder shown at the game's spot (its
--                  SetPoint: Cinematic's hook places it again) with Roll
--                  Vision's test drops at Popup location down / right / left
--                  / separate (never dropped); drag: Drag windows on or off
--   speech-chat    the speech-from-behind Move box beside the main chat,
--   speech-none    and with no chat (low in the middle); its lowest sink
--   quest-list     a stand-in for Quest Talk's list in its own spot (TOP at
--                  0.46 of the height, 520 tall) through ns.KeepAboveBars
--   quest-card     a stand-in bubble at its Home (top 300) with a 300-tall
--                  card under it, through ns.KeepAboveBars(bubble, nil, card)
-- (The quest rows go through the shared rule, not Quest Talk's own code: it
-- needs a quest window up. Their spots are Quest Talk's own numbers.)
--   card-subtitle  a card in the subtitle style in the middle of the screen
--                  (ns.PlayCard, the real screen), a line under its name;
--                  -768: on a 1366 x 768 UI (UI scale 1 at 16:9), where its
--                  0.16 of the height sat on the bars before 2026-12-10
-- Each cell: "clear", "over N" (its bottom N under the bars' top, the bars
-- under it), or "off" (past the screen's edge). All pinned "clear", save
-- what can't: see the pins.

local client = arg and arg[1] or "forever"
local qol = not (arg and arg[2] == "noqol")
local F = dofile("Tools/style-lab/frames.lua")
local UI_W, UI_H = 1920, 1080
local bars, chat, box, roll = {}, nil, nil, nil

local BAR_NAMES = { "MainActionBar", "MultiBarBottomLeft", "MultiBarBottomRight", "StanceBar", "PetActionBar" }

local function Install(w)
	F.Install(w)
	-- luacheck: push ignore 111 112 113 121 122
	CinematicDB = { loadQoL = qol }
	InCombatLockdown = function() return false end
	IsMouseButtonDown = function() return false end
	GetUIPanel = GetUIPanel or function() return nil end
	C_Timer.After = function(_, fn) fn() end
	-- luacheck: pop
	for _, name in ipairs(BAR_NAMES) do
		bars[name] = CreateFrame("Frame", name, UIParent)
	end
	chat = CreateFrame("Frame", "ChatFrame1", UIParent)
	box = CreateFrame("Frame", "GroupLootContainer", UIParent)
	box:SetSize(256, 60)
	box:Hide()
	roll = CreateFrame("Frame", "GroupLootFrame1", box)
	roll:SetSize(256, 60)
	roll:SetPoint("BOTTOM", box, "BOTTOM", 0, 0)
	roll:Show()
end

local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)

-- The bars at a layout: each anchored, sized and shown or hidden; and where
-- the game's own layout puts the roll holder's bottom.
local GAME_SPOT = { default = 119, moved = 35, top = 35, side = 35, three = 167, stance = 119 }
local function Bar(name, shown, point, rel, relPoint, x, y, w, h)
	local bar = bars[name]
	bar:ClearAllPoints()
	if not shown then bar:Hide() return end
	bar:SetSize(w, h)
	bar:SetPoint(point, rel, relPoint, x, y)
	bar:Show()
end
local function Layout(layout)
	local main, left = bars.MainActionBar, bars.MultiBarBottomLeft
	if layout == "top" then
		Bar("MainActionBar", true, "TOP", UIParent, "TOP", 0, -12, 540, 44)
		Bar("MultiBarBottomLeft", true, "TOP", main, "BOTTOM", 0, -4, 540, 44)
	elseif layout == "side" then
		Bar("MainActionBar", true, "RIGHT", UIParent, "RIGHT", -12, 0, 44, 540)
		Bar("MultiBarBottomLeft", true, "RIGHT", main, "LEFT", -4, 0, 44, 540)
	else
		Bar("MainActionBar", true, "BOTTOM", UIParent, "BOTTOM", 0, 12, 540, 44)
		Bar("MultiBarBottomLeft", true, "BOTTOM", main, "TOP", 0, 4, 540, 44)
	end
	Bar("MultiBarBottomRight", layout == "three", "BOTTOM", left, "TOP", 0, 4, 540, 44)
	Bar("StanceBar", layout == "stance", "BOTTOMLEFT", left, "TOPLEFT", 0, 4, 200, 30)
	Bar("PetActionBar", layout == "stance", "BOTTOMRIGHT", left, "TOPRIGHT", 0, 4, 200, 30)
end

-- A rect in UIParent's units: left, right, bottom, top.
local function Box(frame)
	local l, b, w, h = F.Rect(frame)
	if not l then return nil end
	local s = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
	return l / s * s, (l + w), b, b + h -- (F.Rect is in screen units: UIParent's scale is 1 here)
end

-- The verdict for one rect: over the bars under it, off the screen, or clear.
local function Verdict(l, r, b, t)
	if not l then return "no rect" end
	if l < -0.5 or r > UI_W + 0.5 or b < -0.5 or t > UI_H + 0.5 then return "off" end
	local worst
	for _, name in ipairs(BAR_NAMES) do
		local bar = bars[name]
		if bar:IsVisible() then
			local bl, br, bb, bt = Box(bar)
			if bl and bl < r and br > l and bb < t and bt > b then
				local depth = bt - b
				worst = worst and math.max(worst, depth) or depth
			end
		end
	end
	if worst then return ("over %d"):format(math.floor(worst + 0.5)) end
	return "clear"
end

local function Settle(frame, times)
	local update = frame and frame:GetScript("OnUpdate")
	for _ = 1, times or 3 do
		if update then pcall(update, frame, 0.1) end
	end
end

local db = ns.db
local rollWindow -- (Roll Vision's window, once made)

local function Rolls(c)
	local place = c.window:match("^rolls%-(%a+)$")
	db.dragPanels, db.handleQuality, db.centerPanels = c.drag == "on", c.drag == "on", false
	db.panelSpots, db.rollSpot = nil, nil
	db.rollWindow, db.rollPlace = true, place
	if ns.CloseRollWindow then ns.CloseRollWindow() end
	box:Show()
	box:ClearAllPoints()
	box:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, GAME_SPOT[c.bars]) -- (the game's layout: the hook places it again)
	if place == "holder" then
		return Verdict(Box(roll))
	end
	if not ns.TestRollWindow then return "no Roll Vision" end
	ns.TestRollWindow(true)
	rollWindow = rollWindow or _G.CinematicRolls
	Settle(rollWindow, 4)
	local verdict = Verdict(Box(rollWindow))
	local game = Verdict(Box(roll))
	if ns.CloseRollWindow then ns.CloseRollWindow() end
	box:Hide()
	return verdict == "clear" and game ~= "clear" and ("rolls " .. game) or verdict
end

local function Speech(c)
	db.speechBehindX, db.speechBehindY = nil, nil
	chat:ClearAllPoints()
	if c.window == "speech-chat" then
		chat:SetSize(430, 170)
		chat:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 32, 80)
		chat:Show()
	else
		chat:Hide()
	end
	rawset(_G, "ChatFrame1", c.window == "speech-chat" and chat or nil)
	if not ns.SpeechBehindSpot then return "no speech" end
	local left, bottom, width, height, floor = ns.SpeechBehindSpot()
	rawset(_G, "ChatFrame1", chat)
	local verdict = Verdict(left, left + width, bottom, bottom + height)
	if verdict ~= "clear" then return verdict end
	-- (The lines sink to the floor: the lowest one's bottom there.)
	return Verdict(left, left + width, floor or 10, (floor or 10) + 20)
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
		if ns.KeepAboveBars then ns.KeepAboveBars(standIn) end
		return Verdict(Box(standIn))
	end
	standIn:SetSize(440, 120)
	standIn:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 700, 300)
	card:SetSize(440, 300)
	card:ClearAllPoints()
	card:SetPoint("TOP", standIn, "BOTTOM", 0, -12)
	card:Show()
	if ns.KeepAboveBars then ns.KeepAboveBars(standIn, nil, card) end
	local l, _, _, t = Box(standIn)
	local _, _, b = Box(card)
	return Verdict(l, l + 440, b, t)
end

local cardFrame
local function Card(c)
	if not ns.PlayCard then return "no cards" end
	local small = c.window == "card-subtitle-768"
	if small then F.SetUISize(1366, 768) end
	cardFrame = cardFrame or CreateFrame("Frame", nil, UIParent)
	cardFrame:SetAllPoints(UIParent)
	local look = setmetatable({ combatPlace = "screen", combatStyle = "subtitle", combatOffsetX = 0, combatOffsetY = 0,
		combatAnim = "fade" }, { __index = ns.CardLook("zone") })
	local w, h = UIParent:GetWidth(), UIParent:GetHeight()
	ns.PlayCard(cardFrame, look, w, h, 1, { name = "Goldshire", sub = "Elwynn Forest" })
	local cue = cardFrame.cue
	local l, r, b, t = Box(cue.text)
	if l and cue.sub:IsShown() then
		local sl, sr, sb = Box(cue.sub)
		if sl then l, r, b = math.min(l, sl), math.max(r, sr), math.min(b, sb) end
	end
	local verdict = Verdict(l, r, b, t)
	if ns.ClearCard then ns.ClearCard(cardFrame) end
	if small then F.SetUISize(UI_W, UI_H) end
	return verdict
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "windows-clear-bars",
	fixed = { client = client, qol = tostring(qol) },
	dims = {
		{ "window", { "rolls-holder", "rolls-down", "rolls-right", "rolls-left", "rolls-separate",
			"speech-chat", "speech-none", "quest-list", "quest-card", "card-subtitle", "card-subtitle-768" } },
		{ "bars", { "default", "moved", "top", "side", "three", "stance" } },
		{ "drag", { "off", "on" } },
	},
	cell = function(c)
		Layout(c.bars)
		if c.window:find("^rolls") then return Rolls(c) end
		if c.window:find("^speech") then return Speech(c) end
		if c.window:find("^card") then return Card(c) end
		return Quest(c)
	end,
	pins = {
		{ "", "clear" },
	},
})
