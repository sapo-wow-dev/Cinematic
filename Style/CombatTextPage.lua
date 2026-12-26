-- What the Combat Text icon's pages share with the rest: its two tabs, the mix of hits a preview plays, and the
-- welcome window's demo. The page itself: Style/CombatTextMenu.lua. (CombatTextStyle.lua draws the numbers,
-- CombatTextTexts.lua holds every text's settings.)
local _, ns = ...
ns.Module("style", function() -- (the rest of this file: only with Style loaded, Modules.lua)
local L = ns.L

-- A mix of hits: { time, text, its hit, its cast in seconds (a Fireball's 2.5, an instant's 0: CastSize, CastTime) },
-- spells of every school in it.
local MIX = { { 0, "spellFire", nil, 2.5 }, { 0.35, "swing" }, { 0.7, "spellFrost", nil, 0 },
	{ 1.0, "spellCrit", "spellFire", 2.5 }, { 1.02, "swing" }, { 1.05, "spellShadow" },
	{ 1.35, "spellShadow" }, { 1.7, "swingCrit" }, { 2.0, "spellArcane" }, { 2.3, "ability" }, { 2.6, "spellNature" },
	{ 2.45, "pet" }, { 2.85, "missDodge" }, { 3.1, "spellHoly" }, { 3.4, "spellMissResist" } }
ns.COMBAT_TEXT_MIX = MIX

-- The Combat Text icon's two tabs (the Style hub's since 2026-12-09; Interface >
-- Info's from 2026-12-05): Combat Text, the numbers over heads, and Text on You, yours beside
-- you. Text on You is WoW Forever only (SelfTextPage.lua): on retail no tabs,
-- the title stays where it was. title: the page's, put under them.
function ns.CombatTextTabs(content, title, picked)
	if ns.isRetail or not ns.CreateSelfTextStylePanel then return end
	local panel = ns.PageTabs(content, {
		{ L["Combat Text"], "Combat Text Style", L["Your damage and healing numbers, over heads."] },
		{ L["Text on You"], "Self Text Style", L["Your floating combat text, drawn beside you."] },
	}, picked)
	title:ClearAllPoints()
	title:SetPoint("TOPLEFT", panel, "BOTTOMLEFT", 8, -14)
end

-- The welcome window's Combat Text demo (ShowMe.lua): this page's preview, a
-- nameplate as yours look, on the screen near its top (over the faded
-- window), the page's mix of hits played on it twice. Your numbers' look,
-- whether the page is on or not: it's what they'd look like.
local DEMO_PASSES, DEMO_EVERY = 2, 4 -- (rounds of the mix, seconds apart)
local demo
-- big: a list row's, whose window is all the way out: bigger, over your character's head.
function ns.ShowCombatTextDemo(on, big)
	if not on then
		if demo then
			demo.round = demo.round + 1
			demo:Hide()
		end
		return true
	end
	if not ns.MakePlateRowLookPreview then return false end
	if not demo then
		demo = CreateFrame("Frame", nil, UIParent)
		demo:SetSize(480, 170)
		demo:SetFrameStrata("FULLSCREEN")
		demo:EnableMouse(false)
		local preview = ns.MakePlateRowLookPreview(demo, 480, "others")
		preview:SetPoint("TOPLEFT")
		preview:SetHeight(170) -- (room over the plate for the numbers' climb, as on the page)
		-- (Both plates placed as on the page; the numbers on the one shown.)
		local drawn = preview.drawnPlate or preview.plate
		drawn:ClearAllPoints()
		drawn:SetPoint("BOTTOM", preview, "BOTTOM", 0, 44 / 1.6)
		if preview.gamePlate then
			preview.gamePlate:ClearAllPoints()
			preview.gamePlate:SetPoint("BOTTOM", preview, "BOTTOM", 0, preview.plateLift)
		end
		-- (the numbers over it, past its top: not in it, which clips)
		local layer = CreateFrame("Frame", nil, demo)
		layer:SetAllPoints(preview)
		layer:SetFrameLevel(math.min(preview:GetFrameLevel() + 30, 9000))
		layer.zoom = 1
		demo.preview, demo.layer, demo.round = preview, layer, 0
		-- (Not the page's picker, Scene button or "not saved" tag: they're the
		-- page's, and showed on the screen, 2026-11-20. Hiding them didn't
		-- hold (something shows them again after), so in this copy of the
		-- preview they go onto a frame that's never shown.)
		local away = CreateFrame("Frame", nil, demo)
		away:Hide()
		for _, piece in ipairs(preview.pagePieces or {}) do piece:SetParent(away) end
	end
	demo:SetScale(big and 1.5 or 1)
	-- (Big: the numbers alone, without the plate and the dark box behind it, which are for beside a window.)
	demo.preview:SetAlpha(big and 0 or 1)
	demo:ClearAllPoints()
	if big then
		demo:SetPoint("CENTER", UIParent, "CENTER", 0, UIParent:GetHeight() * 0.16 / 1.5)
	else
		demo:SetPoint("TOP", UIParent, "TOP", 0, -130)
	end
	demo:Show()
	demo.round = demo.round + 1
	local this = demo.round
	for pass = 0, DEMO_PASSES - 1 do
		for _, step in ipairs(MIX) do
			C_Timer.After(pass * DEMO_EVERY + step[1], function()
				if this == demo.round and demo:IsShown() then
					demo.played = (demo.played or 0) + 1
					ns.CombatTextSample(demo.preview.plate, step[2], demo.layer, step[3], step[4])
				end
			end)
		end
	end
	return true
end
-- (For the shelf's test: shown, and how many hits it's played.)
function ns.CombatTextDemoState()
	local pieces = 0
	for _, piece in ipairs(demo and demo.preview.pagePieces or {}) do
		if piece:IsVisible() then pieces = pieces + 1 end
	end
	return demo ~= nil and demo:IsShown(), demo and demo.played or 0, pieces
end
end) -- (ns.Module "style")
