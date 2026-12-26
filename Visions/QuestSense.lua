-- (Hidden for now, the user 2026-12-25: ns.questSenseParked, Core.lua.)
-- Cinematic: Quest Vision's Quest Sense (questSense): a key of yours (CINEMATIC_QUESTSENSE, none to start with) lights the
-- mobs and NPCs near you that you still need, and a quest object close in front of you (about 10 yards), for some seconds, and dims the
-- world: light gathers at your feet, bursts, and a wave runs out; the marks and the object answer as it passes, and a soft
-- ring goes out every 2 s till it ends (Tools/quest-sense-mock.src.html, the user's pick 2026-12-26). The marks and the light are Quest Vision's own (ns.questSensing: Core.lua's ns.QuestMobsShow and
-- ns.QuestVisionSetting); this only starts and ends it, and draws the dim and the ring that runs out from you.
-- In a fight: the marks (the object's light needs settings the game locks then; one already on goes on). It works
-- wherever Quest Vision's page is on, CineMode or not: you pressed the key.
-- Cost: nothing till the key. Then a loop till it's over (0.8 s past its end): about 20 set calls a frame in the wave's
-- first 1.3 s, 5 in a pulse, none between; the marks looked over 4 times a second (ns.QuestSenseMarks).
local _, ns = ...
local CreateFrame, _, C_Timer = ns.TimedFile("Visions/QuestSense.lua")
ns.Module("visions", function()

local DIM_IN, DIM_OUT = 0.3, 0.8
local GATHER, RUN, PULSE, EVERY = 0.16, 1.15, 1.7, 2 -- (seconds: to your feet, out; a later ring's, one each)
local NEAR, FAR, OBJECT = 0.24, 0.42, 0.34 -- (after the burst: when what's near, further off and the object answer)
local MOST = 0.6 -- (past it the mobs themselves are lost: probe qe2c1)
local dim, wave, loop
local lit, endsAt, startedAt, level, run, from, looked = false, 0, 0, 0, 0, 0, 0

local function Out(p) -- (fast, then slowing)
	p = 1 - math.min(1, math.max(0, p))
	return 1 - p * p * p
end

-- The wave, for the game and the page's picture. wave.Draw(t, high, x, y): as it is t seconds after the key, on a view
-- high units high, your feet at x, y from its anchor's middle. (Sizes: shares of the height.) False: nothing up.
local EDGE = { 1, 0.55, 0.35, 0.2 } -- (one bright edge, soft on its inside: the ring four times, each a touch smaller)
function ns.NewQuestSenseWave(parent, anchor, point)
	local it = { up = false }
	local function Tex(file, sub, r, g, b)
		local texture = parent:CreateTexture(nil, "ARTWORK", nil, sub)
		texture:SetTexture(ns.TEXTURES .. file)
		texture:SetBlendMode("ADD")
		texture:SetVertexColor(r, g, b)
		texture:Hide()
		return texture
	end
	it.glow = Tex("CraftGlow", 1, 1, 0.82, 0.275)
	it.flare = Tex("CraftFlare", 3, 1, 0.91, 0.59)
	it.rings = {}
	for i = 1, #EDGE do it.rings[i] = Tex("CraftRing", 2, 1, 0.82, 0.275) end
	local function Show(texture, wide, tall, alpha)
		texture:SetShown(alpha > 0.004)
		if alpha <= 0.004 then return end
		texture:SetSize(wide, tall)
		texture:SetAlpha(math.min(1, alpha))
	end
	function it.Hide()
		if not it.up then return end
		it.up = false
		it.glow:Hide()
		it.flare:Hide()
		for _, ring in ipairs(it.rings) do ring:Hide() end
	end
	function it.Draw(t, high, x, y)
		local since = t - GATHER
		local later = since >= EVERY and since % EVERY or nil -- (a later ring)
		if t < 0 or since >= RUN and not later or later and later >= PULSE then
			it.Hide()
			return false
		end
		it.up = true
		if it.x ~= x or it.y ~= y then
			it.x, it.y = x, y
			for _, ring in ipairs(it.rings) do ring:SetPoint("CENTER", anchor, point or "CENTER", x, y) end
			it.glow:SetPoint("CENTER", anchor, point or "CENTER", x, y)
			it.flare:SetPoint("CENTER", anchor, point or "CENTER", x, y)
		end
		if since < 0 then
			local p = t / GATHER
			local wide = (0.43 - 0.36 * p) * high
			for i, ring in ipairs(it.rings) do Show(ring, wide, wide * 0.36, i == 1 and p * 0.9 or 0) end
			Show(it.glow, 0.25 * high, 0.1 * high, p * 0.9)
			Show(it.flare, 1, 1, 0)
			return true
		end
		local p = later and later / PULSE or since / RUN
		local wide = (0.06 + (later and 1.58 or 2.75) * Out(p)) * high
		local fade = (1 - p) ^ 1.3 * (later and 0.3 or 1)
		for i, ring in ipairs(it.rings) do
			local w = wide * (1 - (i - 1) * 0.011)
			Show(ring, w, w * 0.36, fade * EDGE[i])
		end
		local flash = later and 0 or math.max(0, 1 - since / 0.45)
		flash = flash * flash
		Show(it.glow, 0.75 * high, 0.275 * high, flash)
		Show(it.flare, 0.43 * high, 0.16 * high, flash)
		return true
	end
	return it
end

-- Where your feet are on the screen, from its middle, in the wave's units (k: UIParent's in them). Across: Shoulder
-- Cam's own sum. Down: about two yards below what the camera looks at, by the zoom, and its tilt's drop. (An estimate:
-- the game doesn't tell. Kept on the screen.)
local HIGH = 1.9 -- yards
local function Feet(k)
	local width, height = UIParent:GetWidth(), UIParent:GetHeight()
	local view = ns.ShoulderViewWidth and tonumber(ns.ShoulderViewWidth()) or 1
	local zoom = math.max(4, GetCameraZoom and tonumber(GetCameraZoom()) or 10)
	local x = ns.ShoulderYouShift and tonumber(ns.ShoulderYouShift()) or 0
	local tilt = ns.ShoulderTilt and ns.ShoulderTilt.Lift and tonumber(ns.ShoulderTilt.Lift(zoom, 1)) or 0
	local y = tilt - HIGH / (zoom * view) * width / 2
	return x * k, math.max(-0.36 * height, math.min(-0.1 * height, y)) * k
end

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
	wave = ns.NewQuestSenseWave(loop, WorldFrame)
	ns.SetOnUpdate(loop, function(self, elapsed)
		local strongest = lit and math.min(MOST, tonumber(ns.Setting("questSenseDim")) or 0) or 0
		local now = GetTime()
		local t = now - startedAt
		local was = level
		if lit then
			-- (It darkens as the burst goes, a little too far for a moment.)
			local since = t - GATHER
			level = since <= 0 and from or from + (strongest - from) * Out(since / DIM_IN)
			if strongest > from then level = math.min(MOST, level + strongest * 0.3 * math.max(0, 1 - math.abs(since - 0.2) / 0.2)) end
			local k = UIParent:GetEffectiveScale() / self:GetEffectiveScale()
			-- (Where you are: followed while a ring is up, asked once more a second between.)
			if wave.up or not self.x or now - self.asked > 1 or t < GATHER then
				self.asked, self.x, self.y = now, Feet(k)
			end
			wave.Draw(t, UIParent:GetHeight() * k, self.x, self.y)
		else
			wave.Hide()
			level = math.max(0, level - elapsed * MOST / DIM_OUT)
		end
		if level ~= was then
			dim:SetAlpha(level)
			dim:SetShown(level > 0)
		end
		if now - looked >= 0.25 or t < 0.1 then
			looked = now
			ns.QuestSenseMarks(lit, startedAt + GATHER + NEAR, startedAt + GATHER + FAR)
		end
		local busy = ns.QuestSenseMarksStep(lit)
		if not lit and level == 0 and not busy then self:Hide() end
	end, function() -- (failing: nothing left dark, no mark left big)
		dim:Hide()
		wave.Hide()
		pcall(ns.QuestSenseMarksStop)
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
	run, looked = run + 1, 0
	loop:Show()
	Tell()
end

-- Whether its key does anything now: its row and Quest Vision's page on (and Enable Visions).
function ns.QuestSenseReady()
	local db = ns.db
	return db and not ns.questSenseParked and db.questVision and db.questSense and not ns.MasterOff("questVision", db) or false
end

function ns.StartQuestSense(seconds)
	if not ns.QuestSenseReady() then return false end
	if not dim then Make() end
	lit, ns.questSensing = true, true
	run = run + 1
	local mine, time = run, seconds or tonumber(ns.db.questSenseTime) or 6
	startedAt, endsAt, from, looked = GetTime(), GetTime() + time, level, 0
	loop:Show()
	if ns.QuestGlowAnswer then ns.QuestGlowAnswer(startedAt + GATHER + OBJECT) end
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
	return lit, lit and endsAt - GetTime() or 0, level, loop ~= nil and loop:IsShown() and true or false, wave, dim, loop
end
end) -- (ns.Module "visions")
