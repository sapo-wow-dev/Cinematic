-- Windows placed again as the bottom bars fade in or out (fix card
-- Tools/audits/2026-12-10-bars-fade-replace.md): a window Cinematic placed
-- clear of the bars (the shared rule, AddonSupport.lua) moves again when
-- Cinematic's own fade takes a counted bar across the rule's line (0.05):
-- up clear of bars come back, down to its own spot with them gone. The
-- audit kit's matrix (Tools/offline/matrix.lua), one load per client:
--   python -I Tools/offline/run.py Tools/offline/barsfadeagainmatrix.lua forever [qol|noqol] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/barsfadeagainmatrix.lua forever qol --base <ref>
-- qol: Quality of life loaded (CenterPanels lifts the game's roll holder and
-- Roll Vision's panels with it); noqol: left out (Roll Vision keeps itself
-- clear). Bars: action bars 1 and 2 at the bottom middle, 12-56 and 60-104,
-- moved in Edit Mode (the game's roll holder at 35: it counts none), faded
-- by CineMode (Frames.lua's fade, ns.UpdateFrames) with nothing keeping
-- them up.
--   fade   in   the window placed with the bars faded out, then CineMode off:
--               the bars fade in
--          out  placed with the bars up, then CineMode on: they fade out
--   window speech     the speech-from-behind spot, no chat (low in the
--                     middle): its lines' lowest (the sink floor)
--          rolls      the game's roll holder at the game's spot: its bottom
--          rollpanel  Roll Vision's test drops, Popup location Down: their bottom
-- (Quest Talk's bubble and list re-place through its own code, which needs a
-- quest window up: in-game only, the card's Risk.)
-- Each cell: "bottom N" (UIParent's units, rounded) after the fade.
-- luacheck: push ignore 111 112 113 121 122

local client = arg and arg[1] or "forever"
local qol = not (arg and arg[2] == "noqol")
local F = dofile("Tools/style-lab/frames.lua")
local now = 100
local box, roll

local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(w)
	F.Install(w)
	CinematicDB = { loadQoL = qol }
	GetTime = function() return now end
	InCombatLockdown = function() return false end
	IsMouseButtonDown = function() return false end
	UnitAffectingCombat = function() return false end
	MouseIsOver = function() return false end
	UnitIsDeadOrGhost = function() return false end
	UnitIsDead = function() return false end
	UnitIsGhost = function() return false end
	GetMouseFoci = function() return {} end
	ChatEdit_GetActiveWindow = function() return nil end
	UnitExists = function() return false end
	C_Minimap = setmetatable({ GetNumTrackingTypes = function() return 0 end },
		{ __index = function() return function() end end })
	GetUIPanel = GetUIPanel or function() return nil end
	C_Timer.After = function(_, fn) fn() end
	local main = CreateFrame("Frame", "MainMenuBar", UIParent)
	main:SetSize(540, 44)
	main:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 12)
	local left = CreateFrame("Frame", "MultiBarBottomLeft", UIParent)
	left:SetSize(540, 44)
	left:SetPoint("BOTTOM", main, "TOP", 0, 4)
	main.CinematicDrift, left.CinematicDrift = false, false
	box = CreateFrame("Frame", "GroupLootContainer", UIParent)
	box:SetSize(256, 60)
	box:Hide()
	roll = CreateFrame("Frame", "GroupLootFrame1", box)
	roll:SetSize(256, 60)
	roll:SetPoint("BOTTOM", box, "BOTTOM", 0, 0)
	roll:Show()
end)
local db = ns.db
ns.MarkChatHolders = function() end
ns.IsChatActive = function() return false end
ns.EditModeActive = function() return false end
ns.ChatCamImmersive = function() return false end
rawset(_G, "ChatFrame1", nil)
Minimap.GetZoom = function() return 0 end
Minimap.SetZoom = function() end
Minimap.GetZoomLevels = function() return 3 end

for _, key in ipairs(ns.HANDLE_SWITCHES) do db[key] = true end
db.cineShow = db.cineShow or {}
db.cineShow.mainbar, db.cineShow.bottomleft = false, false
db.hiddenAlpha = 0
db.dragPanels, db.handleQuality, db.centerPanels = false, false, false
db.panelSpots, db.rollSpot, db.speechBehindX, db.speechBehindY = nil, nil, nil, nil
ns.BumpSettings()
ns.BuildManagedList()

local function Passes(cine, seconds)
	for _ = 1, math.floor(seconds / 0.25) do
		now = now + 0.25
		if not ns.FramesPassWanted or ns.FramesPassWanted(false) ~= false then ns.UpdateFrames(cine, 0.25) end
	end
end
local function Bottom(frame)
	local _, b = F.Rect(frame)
	return b
end
local function Out(value) return value and ("bottom %d"):format(math.floor(value + 0.5)) or "none" end

local rollWindow
local function Settle()
	local update = rollWindow and rollWindow:GetScript("OnUpdate")
	for _ = 1, 4 do
		if update then pcall(update, rollWindow, 0.1) end
	end
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "bars-fade-again",
	fixed = { client = client, qol = tostring(qol) },
	dims = {
		{ "window", { "speech", "rolls", "rollpanel" } },
		{ "fade", { "in", "out" } },
	},
	cell = function(c)
		-- (The bars as they start: faded out in CineMode, or up out of it.)
		Passes(c.fade == "in", 6)
		if c.window == "speech" then
			if not ns.SpeechBehindSpot then return "no speech" end
			ns.SpeechBehindSpot() -- (made once, the first time: placed with the bars as they are)
			Passes(c.fade == "out", 6)
			local _, _, _, _, floor = ns.SpeechBehindSpot()
			return Out(floor)
		end
		db.rollWindow, db.rollPlace = c.window == "rollpanel", "down"
		if ns.CloseRollWindow then ns.CloseRollWindow() end
		box:Show()
		box:ClearAllPoints()
		box:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 35) -- (the game's spot: the hook places it again)
		if c.window == "rollpanel" then
			if not ns.TestRollWindow then return "no Roll Vision" end
			ns.TestRollWindow(true)
			rollWindow = rollWindow or _G.CinematicRolls
			Settle()
		end
		Passes(c.fade == "out", 6)
		Settle()
		local out = Out(Bottom(c.window == "rolls" and box or rollWindow))
		if ns.CloseRollWindow then ns.CloseRollWindow() end
		box:Hide()
		return out
	end,
	pins = {
		-- (Bars up after the fade: clear of them, 15 over their top 104.)
		{ "fade=in", "bottom 119" },
		-- (Bars gone: the game's spot (35), the speech lines' floor 10.)
		{ "fade=out window=rolls", "bottom 35" },
		{ "fade=out window=speech", "bottom 10" },
		-- (Roll Vision on: since 2026-12-11 the game's rolls open in the top-left
		-- area (ns.RollsTopLeft, the user's pick), its panels under them, far
		-- above the bars either way: the fade doesn't move them. Were 119 in,
		-- 0 out, under the game's low spot.)
		{ "window=rollpanel", "bottom 770" },
	},
})
-- luacheck: pop
