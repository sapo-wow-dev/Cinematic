-- Cinematic: Quest Vision's Quest Sense (questSense): a key of yours (CINEMATIC_QUESTSENSE, none to start with) lights the
-- mobs and NPCs near you that you still need, and a quest object close in front of you (about 10 yards), for some seconds, and dims the
-- world. The marks and the light are Quest Vision's own (ns.questSensing: Core.lua's ns.QuestMobsShow and
-- ns.QuestVisionSetting); this only starts and ends it, and draws the dim and the ring that runs out from you.
-- In a fight: the marks (the object's light needs settings the game locks then; one already on goes on). It works
-- wherever Quest Vision's page is on, CineMode or not: you pressed the key.
-- Cost: nothing till the key. Then a loop while the dim fades in and the ring runs (1.3 s) and as it fades out (0.8 s),
-- and one timer between.
local _, ns = ...
local CreateFrame, _, C_Timer = ns.TimedFile("Visions/QuestSense.lua")
ns.Module("visions", function()

local DIM_IN, DIM_OUT, WAVE = 0.4, 0.8, 1.3
local MOST = 0.6 -- (past it the mobs themselves are lost: probe qe2c1)
local dim, wave, loop
local lit, endsAt, startedAt, level, run = false, 0, 0, 0, 0

local function Make()
	-- (WorldFrame's own texture, as the Color tint's: the plates and their marks stay bright over it. A frame of ours
	-- lands over them: Atmosphere/Tint.lua. Retail and Classic Era: as the tint has it there, not tested.)
	local host = WorldFrame
	if ns.isRetail or ns.isClassicEra then
		host = CreateFrame("Frame", nil, UIParent)
		ns.CoverWorld(host)
		host:SetFrameStrata("BACKGROUND")
		host:SetFrameLevel(0)
		host:EnableMouse(false)
	end
	dim = host:CreateTexture(nil, "BACKGROUND", nil, 3)
	dim:SetAllPoints()
	dim:SetColorTexture(0.03, 0.04, 0.08, 1)
	dim:Hide()
	loop = CreateFrame("Frame", nil, WorldFrame)
	loop:Hide()
	wave = loop:CreateTexture(nil, "ARTWORK")
	wave:SetTexture(ns.TEXTURES .. "CraftRing")
	wave:SetBlendMode("ADD")
	wave:SetVertexColor(1, 0.82, 0.275)
	wave:SetPoint("CENTER", WorldFrame, "CENTER", 0, -60)
	ns.SetOnUpdate(loop, function(self, elapsed)
		local strongest = lit and math.min(MOST, tonumber(ns.Setting("questSenseDim")) or 0) or 0
		local step = elapsed * MOST / (lit and DIM_IN or DIM_OUT)
		level = level < strongest and math.min(strongest, level + step) or math.max(strongest, level - step)
		dim:SetAlpha(level)
		dim:SetShown(level > 0)
		local t = (GetTime() - startedAt) / WAVE
		if lit and t < 1 then
			local wide = 40 + 1500 * t
			wave:SetSize(wide, wide * 0.36)
			wave:SetAlpha((1 - t) * 0.9)
			wave:Show()
		else
			wave:Hide()
			if level == strongest then self:Hide() end
		end
	end, function() -- (failing: nothing left dark)
		dim:Hide()
		loop:Hide()
	end)
end

-- What it lights, told at once: the plates' pass, the target frame, the object.
local function Tell()
	ns.BumpSettings()
	if ns.plates and ns.plates.RefreshSoon then ns.plates.RefreshSoon() end
	if ns.RefreshTargetQuestIcon then ns.RefreshTargetQuestIcon() end
	if ns.UpdateQuestGlow then ns.UpdateQuestGlow() end
	if ns.WakeQuestGlow then ns.WakeQuestGlow() end
end

function ns.StopQuestSense()
	if not lit then return end
	lit, ns.questSensing = false, nil
	run = run + 1
	loop:Show()
	Tell()
end

-- Whether its key does anything now: its row and Quest Vision's page on (and Enable Visions).
function ns.QuestSenseReady()
	local db = ns.db
	return db and db.questVision and db.questSense and not ns.MasterOff("questVision", db) or false
end

function ns.StartQuestSense(seconds)
	if not ns.QuestSenseReady() then return false end
	if not dim then Make() end
	lit, ns.questSensing = true, true
	run = run + 1
	local mine, time = run, seconds or tonumber(ns.db.questSenseTime) or 6
	startedAt, endsAt = GetTime(), GetTime() + time
	loop:Show()
	Tell()
	C_Timer.After(time, function()
		if mine == run then ns.StopQuestSense() end
	end)
	return true
end

-- The key: starts it, or ends it early.
function Cinematic_QuestSense()
	if lit then ns.StopQuestSense() else ns.StartQuestSense() end
end

-- (Turned off, its page or its row, while it's lit.)
ns.Listen("SETTINGS_CHANGED", function()
	if lit and not ns.QuestSenseReady() then ns.StopQuestSense() end
end)

-- (The tests': lit, seconds left, how dark now, its loop running.)
function ns.QuestSenseState()
	return lit, lit and endsAt - GetTime() or 0, level, loop ~= nil and loop:IsShown() and true or false, wave, dim
end
end) -- (ns.Module "visions")
