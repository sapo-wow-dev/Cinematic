-- Death Vision (Visions, World): while you're dead, the world dims and goes
-- cold and dark edges close in (the death screen), and the Death card shows a
-- moment after (the banner), with the death camera or without it; its page.
-- Out of Atmosphere/Tint.lua (2026-11-21), so it's left out with the rest of Visions (Modules.lua): the
-- tint calls in only while it's here (ns.CreateDeathScreen, ns.UpdateDeathVision,
-- ns.DeathScreenBusy).
local ADDON_NAME, ns = ...
local _, _, C_Timer = ns.TimedFile("Atmosphere/DeathVision.lua")
ns.Module("visions", function() -- (the rest of this file: only with Visions loaded, Modules.lua)
local L = ns.L
local T = ns.TintParts -- (the tint's own helpers: Tint.lua)
local Approach, CreateVignette, SetVignette, SetGradient = T.Approach, T.CreateVignette, T.SetVignette, T.SetGradient
local db -- (the saved settings, from login: ns.CreateDeathScreen)

-- Death screen: while you're dead, the world goes dim and cold and a
-- heavy vignette closes in. Its own overlay, beside the tint and under the UI
-- (so the release button stays clear). Fades in slowly, clears quickly (or,
-- released to a spirit healer's wave, over the wait).
local DEATH_COLOR = { 0.6, 0.63, 0.75 } -- multiply: dimmer, drained toward grey-blue
local DEATH_VIGNETTE = 0.95             -- edge darkness at full strength
local DEATH_VIGNETTE_START = 0.1        -- fraction of the screen each edge covers as it starts
                                        -- creeping in (at full: deathVignetteSize)
local DEATH_FADE_IN, DEATH_FADE_OUT = 3, 1 -- seconds (the wash; the vignette's creep: deathVignetteTime)
local deathFrame, deathWash, deathEdges
local deathLevel, deathCreep = 0, 0

local function CreateDeathScreen()
	deathFrame = CreateFrame("Frame", nil, UIParent)
	ns.CoverWorld(deathFrame)
	deathFrame:SetFrameStrata("BACKGROUND")
	local tint = T.Frame() -- (nil with Atmosphere left out: the tint's level, 0)
	deathFrame:SetFrameLevel(tint and tint:GetFrameLevel() or 0) -- (under the letterbox, like the tint)
	deathFrame:EnableMouse(false)
	ns.AddOverlay(deathFrame)
	deathWash = deathFrame:CreateTexture(nil, "BACKGROUND")
	deathWash:SetAllPoints()
	deathWash:SetColorTexture(1, 1, 1, 1)
	deathWash:SetBlendMode("MOD")
	deathEdges = CreateVignette(deathFrame)
	deathFrame:Hide()
end

-- level: the wash; creep: the vignette, which darkens and closes in slowly
-- (eased, so it starts gently and settles).
-- The edges drift in and out a little meanwhile, on top of the creep: two
-- slow waves of different lengths, so it never quite repeats. In shares of
-- the screen, at full creep (less as they clear, none once clear).
local DEATH_DRIFT = 0.03
local DEATH_DRIFT_PERIODS = { 7, 11.3 } -- seconds
local deathWashColor = { 1, 1, 1, 1 }

local function ApplyDeathScreen(level, creep)
	local s = level * db.deathScreenStrength
	local c = creep * creep * (3 - 2 * creep)
	local v = c * db.deathScreenStrength
	local t = GetTime() * 2 * math.pi
	local drift = (0.6 * math.sin(t / DEATH_DRIFT_PERIODS[1]) + 0.4 * math.sin(t / DEATH_DRIFT_PERIODS[2]))
		* DEATH_DRIFT * c
	local size = DEATH_VIGNETTE_START + (db.deathVignetteSize - DEATH_VIGNETTE_START) * c + drift
	for i = 1, 3 do
		deathWashColor[i] = 1 - (1 - DEATH_COLOR[i]) * s
	end
	SetGradient(deathWash, "VERTICAL", deathWashColor, deathWashColor)
	SetVignette(deathEdges, size, DEATH_VIGNETTE * v)
	deathFrame:SetShown(level > 0 or creep > 0)
end

-- Seconds until the area spirit healer's next wave resurrects you (a ghost in
-- its circle), or 0.
local function WaveTimeLeft()
	if not (GetAreaSpiritHealerTime and ns.Flag(UnitIsGhost("player"))) then
		return 0
	end
	local ok, left = pcall(function()
		local t = GetAreaSpiritHealerTime()
		return type(t) == "number" and t > 0 and t or 0
	end)
	return ok and left or 0
end

-- Clearing: waiting on a wave, the screen lifts over the wait, landing as you
-- come back; otherwise (a res, a corpse run) quickly.
local function DeathFadeOut(current, wave)
	return wave > 0 and current > 0 and wave / current or DEATH_FADE_OUT
end

-- Released, the vignette stays (closing all the way in, if you released
-- before it had) and lifts slowly, then fast at the end: waiting on a wave,
-- over the wait (fast for its last WAVE_FAST seconds); on a corpse run, as you
-- near your body (fast within CORPSE_FAST yards, gone by CORPSE_NEAR; full
-- where you came back, however far that is). Where your body lies: your own
-- position while dead (saved here), or after a reload the game's corpse
-- marker on the map.
local LIFT_KNEE = 0.8       -- share of the dark still there as the fast part starts
local WAVE_SLOW, WAVE_FAST = 30, 5 -- seconds left: starts lifting, then fast
local WAVE_LAST = 1         -- seconds left: the wave's bringing you back
local WAVE_EASE = 0.5       -- the fast part's curve (see Lift)
local CORPSE_FAST, CORPSE_NEAR = 80, 30 -- yards: fast from here, gone by here
                            -- (about where you can come back to life)
local CORPSE_CHECK = 0.25   -- seconds between checks
local CORPSE_FOLLOW = 1     -- seconds the vignette takes to follow a change as you walk
                            -- (closing in, never faster than deathVignetteTime)
local corpse = { checkedAt = 0 }

-- Whether this is a place for it: the Die scene's When (none in dungeons and
-- raids to start with), its tick aside. Cameras left out: not in an instance.
local function PlaceFits()
	if ns.DeathWhenFits then return ns.DeathWhenFits() end
	local place = ns.GetPlaceType()
	return place ~= "dungeon" and place ~= "raid" and place ~= "pvp"
end
-- Dead with something to show: the dark and the banner go by this, the death
-- camera on or off (2026-12-25, the user; before, both waited for it, so with
-- the camera off the page did nothing). The camera stopped by hand (its Exit
-- button) takes them with it, as before. Alive, one check.
function ns.DeathVisionMoment()
	if not ns.IsDead() then return false end
	if GetTime() < (ns.deathTestUntil or 0) then return true end
	if ns.stoppedCam == "death" then return false end
	return ns.DeathConditionsMet() and PlaceFits()
end
-- The dark wanted: its page and row on. (inCine: Allow outside CineMode asked too.)
-- (Held to CineMode, its Outside CineMode row's start since 2026-12-18: on too while CineMode is off only because you lie dead,
-- with no death camera to keep it. A new player with that camera off never saw the dark. Checkup 2026-12-26.)
local function DarkOn(inCine)
	return db.enabled and db.deathVisionDark ~= false
		and (inCine and not ns.cineOffCorpse and ns.Setting or ns.PageSetting)("deathScreen") and true or false
end

-- How much dark is left (0-1) with value (seconds or yards) still to go:
-- full at far, LIFT_KNEE at knee, none at near. ease under 1 keeps more of it
-- through the fast part, gone right at near (the edges shrink and fade
-- together, so a straight line looked gone well before the end: tested).
local function Lift(value, far, knee, near, ease)
	if value >= knee then
		local slow = far > knee and math.min(1, (value - knee) / (far - knee)) or 1
		return LIFT_KNEE + (1 - LIFT_KNEE) * slow
	end
	return LIFT_KNEE * math.max(0, (value - near) / (knee - near)) ^ (ease or 1)
end

local function Number(value)
	if type(value) == "number" and not (issecretvalue and issecretvalue(value)) then
		return value
	end
end

local function PlayerPosition()
	local ok, y, x, _, instance = pcall(UnitPosition, "player")
	if ok and Number(y) and Number(x) then
		return x, y, instance
	end
end

-- From the game's corpse marker: both on the map you're on, its size in yards.
local function CorpseDistanceFromMap()
	if not (C_DeathInfo and C_DeathInfo.GetCorpseMapPosition and C_Map and C_Map.GetBestMapForUnit) then
		return nil, "no corpse API"
	end
	local ok, distance = pcall(function()
		local map = C_Map.GetBestMapForUnit("player")
		local body = map and C_DeathInfo.GetCorpseMapPosition(map)
		local me = body and C_Map.GetPlayerMapPosition(map, "player")
		local width, height = C_Map.GetMapWorldSize(map)
		if not (me and Number(body.x) and Number(body.y) and Number(me.x) and Number(me.y)
			and Number(width) and Number(height) and width > 0) then
			return nil
		end
		return math.sqrt(((body.x - me.x) * width) ^ 2 + ((body.y - me.y) * height) ^ 2)
	end)
	return ok and distance or nil, ok and (distance and "map" or "not on this map") or "error"
end

-- Yards to your body, and where that came from; nil if unknown.
local function CorpseDistance()
	local x, y, instance = PlayerPosition()
	if corpse.x and x and instance == corpse.instance then
		return math.sqrt((x - corpse.x) ^ 2 + (y - corpse.y) ^ 2), "saved"
	end
	return CorpseDistanceFromMap()
end

-- Your body's whereabouts unknown (you died in a dungeon, or the game won't
-- say): it's as if it were FAKE_DISTANCE yards off, the vignette lifting
-- evenly (no fast part) with the ground you cover; where your position isn't
-- known either, with time, at a run.
local FAKE_DISTANCE = 1000 -- yards
local FAKE_SPEED = 7       -- yards a second, with no position to go by
local FAKE_JUMP = 30       -- yards in one check: a teleport (the graveyard), not walked

local function FakeCorpseRun()
	local now = GetTime()
	local x, y, instance = PlayerPosition()
	local walked = 0
	if x and corpse.fakeX and instance == corpse.fakeInstance then
		walked = math.sqrt((x - corpse.fakeX) ^ 2 + (y - corpse.fakeY) ^ 2)
		if walked > FAKE_JUMP then walked = 0 end
	elseif not x and corpse.fakeAt then
		walked = (now - corpse.fakeAt) * FAKE_SPEED
	end
	corpse.fakeX, corpse.fakeY, corpse.fakeInstance, corpse.fakeAt = x, y, instance, now
	corpse.walked = (corpse.walked or 0) + walked
	return math.max(0, 1 - corpse.walked / FAKE_DISTANCE)
end

-- The vignette while waiting on a wave (nil: no wave). The game counts the
-- wait in whole seconds, so it's counted down smoothly here from each change
-- of the game's number (read every frame meanwhile, so it's caught at once):
-- read as is, the edges moved in a step each second.
local function WaveLevel(now)
	local wave = WaveTimeLeft()
	if wave <= 0 then
		corpse.waveSeen, corpse.waveEnd = nil, nil
		return nil
	end
	if wave ~= corpse.waveSeen then
		corpse.waveSeen, corpse.waveEnd = wave, now + wave
	end
	-- In its last second, no corpse run as it ends (the wave brings you back).
	-- Before that, a wave gone means you walked out of its circle: the corpse
	-- run takes over (the edges went with it: tested).
	corpse.waited = corpse.waveEnd - now < WAVE_LAST
	return Lift(math.max(0, corpse.waveEnd - now), WAVE_SLOW, WAVE_FAST, 0, WAVE_EASE)
end

-- Keeps your body's position while dead, and the vignette wanted once
-- released (0-1; nil when not a ghost or not known).
local function CorpseRunLevel()
	local ghost = ns.Flag(UnitIsGhost("player"))
	-- (By the clock, not by adding up elapsed: the tint's loop looks only 5
	-- times a second while nothing of it fades, and hands over one frame's
	-- time, so the check came about 12 times late. Audit 2026-11-22.)
	local now = GetTime()
	if now - corpse.checkedAt < CORPSE_CHECK and ghost == corpse.ghost then -- (released: check now)
		if corpse.waveEnd then
			corpse.level = WaveLevel(GetTime()) or corpse.level
		end
		return corpse.level
	end
	corpse.checkedAt, corpse.ghost = now, ghost
	local dead = ns.Flag(UnitIsDead("player"))
	if dead and not ghost then
		corpse.x, corpse.y, corpse.instance = PlayerPosition()
	elseif not ghost then
		corpse.x, corpse.start, corpse.waited, corpse.waveEnd = nil, nil, nil, nil -- alive again
		corpse.walked, corpse.fakeX, corpse.fakeAt = nil, nil, nil
	end
	corpse.level = nil
	-- (By its Allow outside CineMode tick too, ns.Setting, as every Vision. Audit 2026-11-25)
	if not (ghost and DarkOn(true)) then
		return nil
	end
	-- (Its place, asked only as a ghost.)
	if not PlaceFits() then
		return nil
	end
	local wave = WaveLevel(GetTime())
	if wave then
		corpse.level = wave
	elseif db.deathCorpseRun and not corpse.waited then
		local distance = CorpseDistance()
		if distance then
			-- Full dark as far away as you've been. (The furthest, not the first
			-- reading: just released, the game can still put you at your body
			-- before moving you to the graveyard, which left it clear: tested.)
			corpse.start = math.max(corpse.start or 0, distance)
			corpse.level = Lift(distance, corpse.start, CORPSE_FAST, CORPSE_NEAR)
		else
			corpse.level = FakeCorpseRun()
		end
	end
	return corpse.level
end

-- For /cine debug corpse.
function ns.GetCorpseDebug()
	db = db or ns.GetDB()
	local distance, source = CorpseDistance()
	local mapDistance, mapSource = CorpseDistanceFromMap()
	return {
		distance = distance, source = source, mapDistance = mapDistance, mapSource = mapSource,
		saved = corpse.x ~= nil, start = corpse.start, level = corpse.level, walked = corpse.walked,
		-- The edges as shown now: how far they've crept in (0-1), and the
		-- share of the screen each covers (see ApplyDeathScreen).
		creep = deathCreep, wash = deathLevel,
		edgeSize = DEATH_VIGNETTE_START + (db.deathVignetteSize - DEATH_VIGNETTE_START)
			* deathCreep * deathCreep * (3 - 2 * deathCreep),
		ghost = ns.Flag(UnitIsGhost("player")), wave = WaveTimeLeft(),
		shown = deathFrame ~= nil and deathFrame:IsShown(), -- (the overlay up now)
	}
end

local function UpdateDeathScreen(elapsed)
	if not deathFrame then
		return
	end
	local want = DarkOn(true) and ns.DeathVisionMoment()
	local run = CorpseRunLevel()
	-- (Death Vision's Test: as if just dead, until it ends or Stop.)
	local test = ns.deathVisionTest
	if test and GetTime() >= test.endsAt then
		ns.deathVisionTest, test = nil, nil
	end
	-- (Page off: none, its Test too. ns.PageSetting, not the raw value: with
	-- Enable Visions off its Test ran. Not Allow outside CineMode: a Test is
	-- started out of it. Audit 2026-11-25.)
	if test and ns.PageSetting("deathScreen") then
		want, run = true, nil
	end
	local target = want and 1 or 0
	local creepTarget = run or target
	if deathLevel ~= target or deathCreep ~= creepTarget then
		local wave = target == 0 and WaveTimeLeft() or 0
		deathLevel = Approach(deathLevel, target, elapsed,
			target > deathLevel and DEATH_FADE_IN or DeathFadeOut(deathLevel, wave))
		local creepTime
		if creepTarget > deathCreep then
			-- Closing in (after you die, released early, walking away, a new
			-- wave): never faster than the creep after you die.
			creepTime = test and test.creep or math.max(db.deathVignetteTime, run and CORPSE_FOLLOW or 0)
		elseif run then
			creepTime = CORPSE_FOLLOW
		else
			creepTime = DeathFadeOut(deathCreep, wave)
		end
		deathCreep = Approach(deathCreep, creepTarget, elapsed, creepTime)
		ApplyDeathScreen(deathLevel, deathCreep)
	elseif deathCreep > 0 then
		ApplyDeathScreen(deathLevel, deathCreep) -- (settled: still drifting)
	end
end

-- The death banner (a nod to Elden Ring): shortly after you die, the Death
-- event's card (Cards.lua), a Banner to start with: "YOU DIED" in dull red across the middle of the screen on a dark band with soft
-- edges. Or "wasted" (a nod to crime-sandbox films and games): a picture on a
-- flat black band (drawn in Pricedown by Tools/wasted-banner/render.py; the
-- font isn't shipped), sooner and kept up a second longer.
local BANNER_WAIT, WASTED_WAIT = 2, 1.5 -- seconds after you die
local WASTED_TEXTURE = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Textures\\Wasted"
local WASTED_SIZE = 0.1 -- the picture's height, a share of the screen's (4:1 wide)

-- The banner's words: your own with Custom (YOU DIED while left blank).
function ns.DeathBannerWords(style)
	local words = (style or ns.GetDB().deathBannerStyle) == "custom" and ns.GetDB().deathBannerText
	words = type(words) == "string" and words:match("^%s*(.-)%s*$") or ""
	return words ~= "" and words or L["YOU DIED"]
end

-- The Death event's card, in the style picked (style: or this one).
local function DeathCard(style)
	if (style or ns.GetDB().deathBannerStyle) == "wasted" then
		return { name = "", picture = WASTED_TEXTURE, pictureSize = WASTED_SIZE, pictureAspect = 4, holdExtra = 1 }
	end
	return { name = ns.DeathBannerWords(style) }
end
ns.CardSamples = ns.CardSamples or {}
ns.CardSamples.death = function() return DeathCard() end

-- As you die (not dead at login: nil until the first check), its card a
-- moment later; cut short as soon as it's over.
-- (Its page's own switch, not Allow outside CineMode: a card has its own.)
local deathWas, deathAt
local function UpdateDeathBanner()
	local want = db.enabled and ns.IsDead() and ns.PageSetting("deathScreen") and ns.DeathVisionMoment() or false
	if want and deathWas == false then
		local at, style = GetTime(), db.deathBannerStyle
		deathAt = at
		C_Timer.After(style == "wasted" and WASTED_WAIT or BANNER_WAIT, function()
			if deathAt == at and ns.DeathVisionMoment() then
				if ns.Cards then ns.Cards.Fire("death", DeathCard(style)) end -- (none with Visions left out)
			end
		end)
	elseif not want and deathWas then
		deathAt = nil
		if ns.Cards then ns.Cards.Cut("death") end
	end
	deathWas = want
end


-- (The tint's calls: made with it at login, then each of its ticks.)
function ns.CreateDeathScreen()
	db = ns.GetDB()
	CreateDeathScreen()
end
function ns.UpdateDeathVision(elapsed)
	-- (Its page or its Darkness off (or the whole addon), nothing of it showing and no Test:
	-- the screen has nothing to do, so your body's whereabouts aren't read
	-- 5 times a second. What it kept of a death is let go, once, as being
	-- alive again does: turned on while a ghost, it starts from the map's
	-- corpse marker. Tools/inert-plan.md. The banner is the Death card's,
	-- Cards page: as before.)
	-- (ns.PageSetting: the page, not Allow outside CineMode, so a ghost run
	-- out of CineMode keeps where your body lies.)
	if deathLevel ~= 0 or deathCreep ~= 0 or ns.deathVisionTest or (db and DarkOn()) then
		corpse.resting = nil
		UpdateDeathScreen(elapsed)
	elseif not corpse.resting then
		corpse.resting = true
		corpse.x, corpse.start, corpse.waited, corpse.waveEnd, corpse.waveSeen = nil, nil, nil, nil, nil
		corpse.walked, corpse.fakeX, corpse.fakeAt, corpse.level, corpse.ghost = nil, nil, nil, nil, nil
		corpse.checkedAt = 0
	end
	UpdateDeathBanner()
end
-- (Showing or fading: the tint doesn't skip its tick.)
function ns.DeathScreenBusy()
	return deathLevel ~= 0 or deathCreep ~= 0
end

-- Death Vision (Visions, World, 2026-11-19): the death screen's own page, so
-- players can reach it (before, its settings were on the dev copy's Camera
-- Settings page only). Its switch is deathScreen, over its three parts: Darkness
-- (deathVisionDark), Camera (the Die scene's tick) and Banner (the Death card's).
-- Test: the death screen as if you'd just died, for its creep time and a few
-- seconds more (again: stop). creep: its creep time, in place of yours; banner: with the Death card, as a death has
-- it, if its row's ticked (both: the Visions list's demo, ShowMe.lua).
function ns.TestDeathVision(creep, banner)
	if ns.deathVisionTest then
		if ns.deathVisionTest.banner and ns.Cards then ns.Cards.Cut("death") end
		ns.deathVisionTest = nil
		return
	end
	db = db or ns.GetDB()
	local test = { endsAt = GetTime() + (creep or db.deathVignetteTime or 10) + 5, creep = creep }
	ns.deathVisionTest = test
	if banner and ns.Cards and ns.CardOn and ns.CardOn("death") then
		test.banner = true
		C_Timer.After(db.deathBannerStyle == "wasted" and WASTED_WAIT or BANNER_WAIT, function()
			if ns.deathVisionTest == test then ns.Cards.Fire("death", DeathCard(), true) end
		end)
	end
end
function ns.DeathVisionTesting() return ns.deathVisionTest ~= nil end
-- (A safety stop: the death screen put away, its test with it. The tint's
-- step that draws it stops with the rest, so it stayed on, frozen. After
-- /cine resume it comes back if you're still dead. Audit 2026-11-25.)
ns.OnSafetyStop(function()
	ns.deathVisionTest = nil
	deathLevel, deathCreep = 0, 0
	if deathFrame then deathFrame:Hide() end
end)
-- Its overlay (made with the tint at login): the welcome window's demo keeps it
-- out of the whole UI's fade (ShowMe.lua).
function ns.DeathScreenFrame() return deathFrame end

function ns.CreateDeathVisionPanel(kit)
	local canvas, content = kit.CreateScrollPage()
	local title = kit.Label(content, "GameFontNormalLarge", L["Death Vision"])
	title:SetPoint("TOPLEFT", 16, -16)
	local spot = CreateFrame("Frame", nil, content)
	spot:SetSize(1, 18)
	spot:SetPoint("LEFT", title, "RIGHT", 1, 0)
	content.pageHelp, content.pageTitle = spot, title
	local function CameraChanged() if ns.CameraRowsChanged then ns.CameraRowsChanged() end end
	local switch = kit.PageSwitch(content, "deathScreen", L["Enable Page"],
		L["Turns Death Vision on or off."], title, CameraChanged)
	-- (Everything below is made the first time the page is needed, not at
	-- login: Options.lua's lazyPages, 2026-12-03. Not indented a step more.)
	local function MakeBody()
	local stack = kit.Stack(switch, "check")
	local CARD_W, CARD_H, ROW_H = 560, 190, 36
	local LC = ns.LOOK_C or { RAISED = { 0.11, 0.11, 0.12 }, EDGE = { 0.24, 0.24, 0.26, 0.8 } }
	local function Card(height, fill, edge, corner)
		local card = CreateFrame("Frame", nil, content)
		card:SetSize(CARD_W, height)
		if ns.RoundBox then ns.RoundBox(card, fill or LC.RAISED, edge or LC.EDGE, corner or 10) end
		return card
	end
	local function DB() return ns.GetDB() end
	local function PageOn() return ns.PageSetting("deathScreen") and true or false end
	local function Fit() if ns.GRID_KIT and ns.GRID_KIT.FitContentHeight then ns.GRID_KIT.FitContentHeight(content) end end
	local HasCameras = ns.DeathCameraOn ~= nil -- (Cameras left out: none)
	local function CameraPicked() return HasCameras and ns.DeathCameraOn() or false end
	local open, moreOpen = nil, false

	-- The picture: one of the game's own loading screens (a misty shore, its frame and logo cut off), dimmed and
	-- closed in on by the sums of the real screen (ApplyDeathScreen).
	local SCENE = "Interface\\Glues\\LoadingScreens\\LoadScreenGilneasBG2"
	local LEFT, RIGHT, TOP, BOTTOM = 0.004, 0.996, 0.277, 0.845 -- (the painting, a share of the file)
	local picture = Card(CARD_H, { 0.085, 0.1, 0.115 }, { 1, 1, 1, 0.07 }, 14)
	stack:Add(picture, "label", 2)
	if picture.SetClipsChildren then picture:SetClipsChildren(true) end
	local fx = CreateFrame("Frame", nil, picture)
	fx:SetAllPoints()
	local scene = fx:CreateTexture(nil, "BACKGROUND", nil, 2)
	scene:SetAllPoints()
	scene:SetTexture(SCENE)
	local edges = CreateVignette(fx)
	if fx.CreateMaskTexture then
		local card = fx:CreateMaskTexture() -- (cut to the card's rounded shape)
		card:SetAllPoints(fx)
		card:SetTexture(ns.TEXTURES .. "PortalCard", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		scene:AddMaskTexture(card)
		for _, piece in pairs(edges) do piece:AddMaskTexture(card) end
	end
	-- (Its banner: the Death card's words and color, on the band CombatVision.lua draws.)
	local banner = CreateFrame("Frame", nil, fx)
	banner:SetAllPoints()
	banner:SetFrameLevel(fx:GetFrameLevel() + 1)
	local WORDS_H, FLAT_H = 30, 26
	local function Band(h, y)
		local tex = banner:CreateTexture(nil, "BACKGROUND")
		tex:SetPoint("LEFT", 0, y)
		tex:SetPoint("RIGHT", 0, y)
		tex:SetHeight(h)
		return tex
	end
	local middle = Band(WORDS_H * 1.7, 0)
	middle:SetColorTexture(0, 0, 0, 0.7)
	local above, below = Band(WORDS_H * 0.8, WORDS_H * 1.25), Band(WORDS_H * 0.8, -WORDS_H * 1.25)
	above:SetColorTexture(1, 1, 1, 1)
	below:SetColorTexture(1, 1, 1, 1)
	SetGradient(above, "VERTICAL", { 0, 0, 0, 0.7 }, { 0, 0, 0, 0 })
	SetGradient(below, "VERTICAL", { 0, 0, 0, 0 }, { 0, 0, 0, 0.7 })
	local flat = Band(FLAT_H * 1.6, 0)
	flat:SetColorTexture(0, 0, 0, 0.5)
	local wasted = banner:CreateTexture(nil, "ARTWORK")
	wasted:SetTexture(WASTED_TEXTURE)
	wasted:SetSize(FLAT_H * 4, FLAT_H)
	wasted:SetPoint("CENTER")
	local words = banner:CreateFontString(nil, "ARTWORK", "GameFontNormalHuge")
	words:SetPoint("CENTER")
	words:SetWidth(CARD_W - 40)
	words:SetWordWrap(false)
	words.searchSkip = true
	do
		local file = words:GetFont()
		if file then words:SetFont(file, WORDS_H, "") end
	end
	local function BannerWanted() return DB().cardDeathOn and ns.PageSetting("cards") and true or false end
	-- (Drawn on a change; while its eye plays, every frame. Its words only as they change.)
	local function Words()
		local picked = DB().deathBannerStyle == "wasted"
		flat:SetShown(picked)
		wasted:SetShown(picked)
		words:SetShown(not picked)
		middle:SetShown(not picked)
		above:SetShown(not picked)
		below:SetShown(not picked)
		if not picked then
			words:SetText(ns.DeathBannerWords())
			local look = ns.CardLook and ns.CardLook("death")
			words:SetTextColor(look and look.combatInR or 0.72, look and look.combatInG or 0.11, look and look.combatInB or 0.14, 0.9)
		end
	end
	local function Paint(wash, creep, shown, out, drift)
		local db, on = DB(), PageOn()
		local dark = on and db.deathVisionDark ~= false
		local s = dark and wash * db.deathScreenStrength or 0
		scene:SetVertexColor(1 - (1 - DEATH_COLOR[1]) * s, 1 - (1 - DEATH_COLOR[2]) * s, 1 - (1 - DEATH_COLOR[3]) * s)
		scene:SetDesaturated(not on)
		-- (The camera pulling back: a little closer to start with, by its Zoom out.)
		local near = on and CameraPicked() and 0.06 * (1 - out) * math.min(1, db.deathZoom / 4) or 0
		local w, h = (RIGHT - LEFT) * near, (BOTTOM - TOP) * near
		scene:SetTexCoord(LEFT + w, RIGHT - w, TOP + h, BOTTOM - h)
		local c = creep * creep * (3 - 2 * creep)
		SetVignette(edges, DEATH_VIGNETTE_START + (db.deathVignetteSize - DEATH_VIGNETTE_START) * c + drift * c,
			dark and DEATH_VIGNETTE * c * db.deathScreenStrength or 0, 0, 0, 0, CARD_W, CARD_H)
		shown = on and BannerWanted() and shown or 0
		banner:SetShown(shown > 0)
		banner:SetAlpha(shown)
	end
	local playing -- (when the death its eye plays began)
	local function PaintStill()
		if playing then return end
		Words()
		Paint(1, 1, open == "banner" and 1 or 0, 1, 0)
	end
	local player = CreateFrame("Frame", nil, picture) -- (its loop: only while the eye plays)
	player:Hide()
	local function StopPlaying()
		if not playing then return end
		playing = nil
		player:Hide()
		PaintStill()
	end
	local function Share(value) return math.max(0, math.min(1, value)) end
	local function RunTime() return math.max(DB().deathVignetteTime, 7) end
	local function BackTime() return DB().deathCorpseRun and 4 or DEATH_FADE_OUT end -- (the walk back to your body)
	-- Its eye: you die (the wash, the banner, the edges in their own time), then come back.
	ns.SetOnUpdate(player, function()
		local t = playing and GetTime() - playing
		local run, back = RunTime(), BackTime()
		if not t or t > run + back + 0.6 then return StopPlaying() end
		local wash, creep = Share(t / DEATH_FADE_IN), Share(t / math.max(1, DB().deathVignetteTime))
		local shown, out = Share(t - BANNER_WAIT) * Share(BANNER_WAIT + 5 - t), Share(t / 8)
		if t > run then
			local u = Share((t - run) / back)
			wash, out = Share(1 - (t - run) / DEATH_FADE_OUT), 1 - u
			creep = DB().deathCorpseRun and Lift(1 - u, 1, 0.2, 0) or 1 - u
		end
		local turn = GetTime() * 2 * math.pi
		Paint(wash, creep, shown, out, (0.6 * math.sin(turn / DEATH_DRIFT_PERIODS[1])
			+ 0.4 * math.sin(turn / DEATH_DRIFT_PERIODS[2])) * DEATH_DRIFT)
	end, function() -- (failing: turned off, the picture left still)
		playing = nil
		player:Hide()
	end)
	-- (An eye's demo playing: its eye searching, as Craft Vision's.)
	local eyes = {}
	local function Eye(parent, demo, name, line, def, fade)
		ns.DemoNames[demo] = { name, line }
		ns.ShowMeAdd(demo, def)
		if not (ns.MakeDemoEye and ns.ShowMeAvailable(demo)) then return nil end
		local eye = ns.MakeDemoEye(parent, demo, { size = 22, fade = fade })
		eye:SetTip(name, line)
		eyes[#eyes + 1] = eye
		return eye
	end
	local pictureEye = Eye(picture, "death_picture", L["Death Vision"], L["Plays a whole death in the picture."], {
		seconds = function() return RunTime() + BackTime() + 0.8 end,
		start = function()
			Words()
			playing = GetTime()
			player:Show()
		end,
		running = function() return playing ~= nil end,
		stop = StopPlaying })
	if pictureEye then
		pictureEye:SetPoint("TOPRIGHT", picture, "TOPRIGHT", -14, -12)
		pictureEye:SetFrameLevel(fx:GetFrameLevel() + 5)
	end

	-- The rows.
	local card = Card(3 * ROW_H + 8)
	stack:Add(card, "label", 2)
	local rows = {}
	local controls = {} -- (setting -> its control: the kit test's)
	local Relayout
	local function Line(row, from)
		local line = row:CreateTexture(nil, "ARTWORK")
		line:SetColorTexture(1, 1, 1, 0.07)
		line:SetHeight(1)
		line:SetPoint("TOPLEFT", from, 0)
		line:SetPoint("TOPRIGHT", -10, 0)
		return line
	end
	local function DetailRow(parent, n, label, at, kind)
		local row = CreateFrame(kind or "Frame", nil, parent)
		row:SetPoint("TOPLEFT", parent, "TOPLEFT", 4, -(4 + (n - 1) * ROW_H))
		row:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -4, -(4 + (n - 1) * ROW_H))
		row:SetHeight(ROW_H)
		local text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		text:SetPoint("LEFT", at or 12, 0)
		text:SetText(label)
		text.searchSkip = true
		row.text = text
		row.line = Line(row, at or 10)
		return row
	end
	-- (key: a setting, or { name, get, set }; record = false: its own page keeps it for Reset and profiles.)
	local function Switch(row, key, label, tip, right, greyed, onChange, record)
		local sw = CreateFrame("Button", nil, row)
		ns.MakeSwitchLook(sw, 36, 18)
		sw:SetPoint("RIGHT", row, "RIGHT", right, 0)
		sw:SetFrameLevel(row:GetFrameLevel() + 2)
		local own = type(key) == "table" and key or nil
		local name = own and own.name or key
		sw.searchLabel = label
		if not own then sw.settingKey = key end
		local function Get()
			if own then return own.get() and true or false end
			return DB()[key] and true or false
		end
		function sw:Refresh() ns.PaintSwitchLook(self, Get(), not PageOn() or (greyed and greyed()) or false) end
		sw:SetScript("OnClick", function()
			if greyed and greyed() then return end
			local on = not Get()
			if own then own.set(on) else DB()[key] = on end
			if onChange then onChange(on) end
			kit.Refresh()
		end)
		kit.AddControl(sw)
		if not own and record ~= false then kit.RecordKey(content, key) end
		if tip then kit.Tooltip(sw, tip) end
		controls[name] = sw
		return sw
	end
	-- A row of the card: a click opens its own settings under it, or closes them.
	local function Main(id, label)
		local row = CreateFrame("Button", nil, card)
		row:SetSize(CARD_W - 8, ROW_H)
		row.opened = row:CreateTexture(nil, "BACKGROUND")
		row.opened:SetAllPoints()
		row.opened:SetColorTexture(1, 0.82, 0, 0.07)
		row.over = row:CreateTexture(nil, "BACKGROUND")
		row.over:SetAllPoints()
		row.over:SetColorTexture(1, 1, 1, 0.04)
		row.over:Hide()
		row.line = Line(row, 10)
		row.line:SetShown(#rows > 0)
		row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		row.text:SetPoint("LEFT", 12, 0)
		row.text:SetText(label)
		row.text.searchSkip = true
		row.chev = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		row.chev:SetPoint("RIGHT", -14, 0)
		row.chev.searchSkip = true
		row.value = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
		row.value:SetPoint("LEFT", row.text, "RIGHT", 16, 0)
		row.value:SetPoint("RIGHT", row, "RIGHT", id == "camera" and -124 or -90, 0)
		row.value:SetJustifyH("RIGHT")
		row.value:SetWordWrap(false)
		row.value.searchSkip = true
		row:SetScript("OnClick", function() open = open ~= id and id or nil Relayout() end)
		row:SetScript("OnEnter", function() row.over:Show() if row.Hover then row.Hover() end end)
		row:SetScript("OnLeave", function() row.over:Hide() if row.Hover then row.Hover() end end)
		row.id = id
		rows[#rows + 1], rows[id] = row, row
		return row
	end
	local function Sub(row, count)
		local sub = CreateFrame("Frame", nil, card)
		sub:SetSize(CARD_W, count * ROW_H + 8)
		sub:Hide()
		row.sub = sub
		return sub
	end
	local IN, AT = 28, 230 -- (a sub row's name, in from the rows'; its control)
	local function SliderIn(sub, n, key, label, minV, maxV, step, fmt, scale, tip, test)
		local row = DetailRow(sub, n, label, IN)
		local slider = kit.Slider(content, key, "", minV, maxV, step, fmt, scale, PaintStill)
		slider.valueOnly = true
		slider.searchLabel = label
		slider:SetParent(row)
		slider:SetWidth(200)
		slider:SetPoint("LEFT", row, "LEFT", AT, 0)
		slider.title:ClearAllPoints()
		slider.title:SetPoint("LEFT", slider, "RIGHT", 12, 0)
		slider:SetFrameLevel(row:GetFrameLevel() + 2)
		if tip then kit.Tooltip(slider, tip) end
		kit.GreyUnless(slider, test)
		controls[key] = slider
	end
	-- A few choices side by side: a dark rounded well, the picked one raised.
	local WELL, PICKED, CLEAR = { 0.06, 0.06, 0.07 }, { 0.23, 0.23, 0.25 }, { 0, 0, 0, 0 }
	local function Choices(row, name, label, list, get, set, test)
		local bar = CreateFrame("Frame", nil, row)
		bar:SetHeight(26)
		bar:SetPoint("LEFT", row, "LEFT", AT, 0)
		bar:SetFrameLevel(row:GetFrameLevel() + 2)
		bar.searchLabel = label
		if ns.RoundBox then ns.RoundBox(bar, WELL, WELL, 7) end
		bar.buttons = {}
		local x = 2
		for i, choice in ipairs(list) do
			local b = CreateFrame("Button", nil, bar)
			b.words = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
			b.words:SetPoint("CENTER")
			b.words:SetText(choice[2])
			b.words.searchSkip = true
			b:SetSize(math.max(40, math.ceil(b.words:GetStringWidth() or 0) + 22), 22)
			b:SetPoint("LEFT", x, 0)
			x = x + b:GetWidth() + 2
			b:SetScript("OnClick", function()
				if not test() then return end
				set(choice[1])
				kit.Refresh()
				Relayout()
			end)
			b:SetScript("OnEnter", function() if test() and get() ~= choice[1] then b.words:SetTextColor(1, 0.82, 0) end end)
			b:SetScript("OnLeave", function() bar:Refresh() end)
			if choice[3] then kit.Tooltip(b, choice[3]) end
			bar.buttons[i], bar.buttons[choice[1]] = b, b
		end
		bar:SetWidth(x)
		function bar:Refresh()
			local now = get()
			for i, choice in ipairs(list) do
				local b, on = self.buttons[i], now == choice[1]
				b.words:SetTextColor(on and 1 or 0.7, on and 0.82 or 0.7, on and 0 or 0.7)
				if b.on ~= on then
					b.on = on
					if ns.RoundBox then ns.RoundBox(b, on and PICKED or CLEAR, on and PICKED or CLEAR, 6) end
				end
			end
		end
		kit.AddControl(bar)
		controls[name] = bar
		return bar
	end
	-- A row that goes to another page (its name dimmed at the right).
	local function Goes(row, page, go)
		local to = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
		to:SetPoint("RIGHT", -36, 0)
		to:SetText(page)
		to.searchSkip = true
		local chev = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		chev:SetPoint("RIGHT", -14, 0)
		chev:SetText(">")
		chev.searchSkip = true
		local over = row:CreateTexture(nil, "HIGHLIGHT")
		over:SetAllPoints()
		over:SetColorTexture(1, 1, 1, 0.04)
		row:SetScript("OnClick", go)
		row.to = to
	end

	-- Darkness: the world dim and cold, the edges closing in.
	local function Dark() return PageOn() and DB().deathVisionDark ~= false end
	local dark = Main("dark", L["Darkness"])
	Switch(dark, "deathVisionDark", L["Darkness"], L["The world dims and goes cold, and dark edges close in."], -36)
	local sub = Sub(dark, 4)
	SliderIn(sub, 1, "deathScreenStrength", L["Strength"], 10, 100, 5, "%d%%", 100,
		L["How dim the world gets and how dark the edges get."], Dark)
	SliderIn(sub, 2, "deathVignetteSize", L["Edges reach in"], 15, 50, 5, "%d%%", 100,
		L["How far the dark edges reach in from each side of the screen."], Dark)
	SliderIn(sub, 3, "deathVignetteTime", L["Edges creep in over"], 1, 30, 1, L["%d sec"], nil,
		L["How long the dark edges take to close in after you die."], Dark)
	Switch(DetailRow(sub, 4, L["Edges lift as you near your body"], IN), "deathCorpseRun", L["Edges lift as you near your body"],
		L["The dark edges lift as you walk back to your body."], -36, function() return not Dark() end)

	-- Camera: the Die scene's tick (CameraRows.lua), and how its camera moves.
	local function NoCamera() return not HasCameras end
	local function Camera() return PageOn() and CameraPicked() end
	local camera = Main("camera", L["Camera"])
	Switch(camera, { name = "camera", get = CameraPicked, set = function(on) ns.SetDeathCamera(on) end }, L["Camera"],
		L["The camera rises and slowly circles your body until you release or are revived."], -36, NoCamera)
	local cameraEye = ns.CameraTestStart and Eye(camera, "death_camera", L["Camera"], L["Plays the camera on your character."], {
		seconds = 15,
		start = function() ns.CameraTestStart("Death Cam") end,
		running = function() return GetTime() < (ns.deathTestUntil or 0) end,
		blocked = function() return not Camera() and L["Click the row to turn it on first."] or nil end,
		stop = function() ns.CameraTestStop() end }, function() return SettingsPanel end) -- (the window faded, to see it)
	if cameraEye then
		cameraEye:SetPoint("RIGHT", camera, "RIGHT", -90, 0)
		cameraEye:SetFrameLevel(camera:GetFrameLevel() + 2)
		camera.Hover = function() -- (shows while its row is pointed at, or while it plays)
			cameraEye:SetAlpha((camera:IsMouseOver() or cameraEye.running) and 1 or 0)
			if camera:IsMouseOver() then cameraEye:LookRound() end
		end
		cameraEye:HookScript("OnEnter", camera.Hover)
		cameraEye:HookScript("OnLeave", camera.Hover)
		cameraEye:SetAlpha(0)
	end
	-- (Every setting the Death camera has: Auto Cams leaves this camera to this page.)
	sub = Sub(camera, 5)
	SliderIn(sub, 1, "deathOrbitDelay", L["Start after"], 0, 10, 0.5, L["%.1f sec"], nil,
		L["How long after you die before the camera starts turning."], Camera)
	SliderIn(sub, 2, "deathLevel", L["Raise the camera"], 0, 90, 5, "%d°", nil,
		L["How far the camera rises to look down on your body."], Camera)
	SliderIn(sub, 3, "deathZoom", L["Zoom out by"], 0, 15, 0.5, L["%.1f yards"], nil,
		L["How far the camera pulls back while you're dead."], Camera)
	SliderIn(sub, 4, "deathOrbitSpeed", L["Turn speed"], 1, 20, 1, "%d°/sec", nil, nil, Camera)
	Choices(DetailRow(sub, 5, L["Turn"], IN), "turn", L["Turn"],
		{ { "left", L["Left"] }, { "right", L["Right"] }, { "random", L["Random"] } },
		function() return DB().deathOrbitRandomDir and "random" or DB().deathOrbitRight and "right" or "left" end,
		function(value) DB().deathOrbitRandomDir, DB().deathOrbitRight = value == "random", value == "right" end, Camera)
	for _, key in ipairs({ "deathOrbitRandomDir", "deathOrbitRight" }) do kit.RecordKey(content, key) end

	-- Banner: the Death card's row and words (Card Vision's settings, kept there for Reset and profiles).
	local function Banner() return PageOn() and BannerWanted() end
	local function NoCards() return not ns.PageSetting("cards") end
	local bannerRow = Main("banner", L["Banner"])
	Switch(bannerRow, "cardDeathOn", L["Banner"], L["Big words across the screen a moment after you die."], -36, NoCards, nil, false)
	sub = Sub(bannerRow, 2)
	Choices(DetailRow(sub, 1, L["Words"], IN), "words", L["Words"], { { "youdied", L["YOU DIED"] },
		{ "wasted", L["wasted"], L["A picture in its own colors: red with a dark outline on a flat black band."] },
		{ "custom", L["Custom"], L["Your own words."] } },
		function() return DB().deathBannerStyle end, function(value) DB().deathBannerStyle = value end, Banner)
	local ownRow = DetailRow(sub, 2, L["Your words"], IN)
	local box = CreateFrame("EditBox", nil, ownRow)
	box:SetSize(200, 26)
	box:SetPoint("LEFT", ownRow, "LEFT", AT, 0)
	box:SetFrameLevel(ownRow:GetFrameLevel() + 2)
	box:SetAutoFocus(false)
	box:SetMaxLetters(40)
	box:SetFontObject("GameFontHighlight")
	box:SetTextInsets(10, 10, 0, 0)
	if ns.RoundBox then ns.RoundBox(box, WELL, { 0.3, 0.3, 0.32 }, 7) end
	box.hint = box:CreateFontString(nil, "OVERLAY", "GameFontDisable")
	box.hint:SetPoint("LEFT", 10, 0)
	box.hint:SetText(L["YOU DIED"])
	box.hint.searchSkip = true
	kit.Tooltip(box, L["Your own words for the banner; blank shows YOU DIED."])
	local function Save(self)
		DB().deathBannerText = (self:GetText() or ""):match("^%s*(.-)%s*$")
		bannerRow.value:SetText(ns.DeathBannerWords())
		PaintStill()
	end
	box:SetScript("OnTextChanged", function(self, typed)
		self.hint:SetShown((self:GetText() or "") == "")
		if typed then Save(self) end
	end)
	box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
	box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	box.Refresh = function(self)
		if not self:HasFocus() then self:SetText(DB().deathBannerText or "") end
		self:SetEnabled(Banner())
	end
	kit.AddControl(box)
	controls.own = box
	local look = DetailRow(sub, 3, L["Look"], IN, "Button")
	Goes(look, L["Card Vision"], function() ns.OpenCardSettings("death") end)

	-- Where the camera plays: the Die scene's places and rule, as chips (AutoCamsPage.lua's, the same settings).
	local where, whereChips
	if HasCameras and ns.SceneWhereChips then
		where = Main("where", L["Where"])
		sub = Sub(where, 1)
		whereChips = ns.SceneWhereChips(sub, kit, { id = function() return "Death" end, changed = CameraChanged, x = IN,
			off = function() return not Camera() end })
		whereChips:SetPoint("TOPLEFT", sub, "TOPLEFT", 4, -4)
		controls.where = whereChips
	end

	-- + More: when it shows, and what else comes with it.
	local moreBtn = CreateFrame("Button", nil, content)
	moreBtn:SetSize(160, 24)
	moreBtn.words = moreBtn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	moreBtn.words:SetPoint("LEFT", 2, 0)
	moreBtn.words:SetWidth(160)
	moreBtn.words:SetJustifyH("LEFT")
	moreBtn.words.searchSkip = true
	local moreGlow = moreBtn:CreateTexture(nil, "HIGHLIGHT")
	moreGlow:SetAllPoints()
	moreGlow:SetColorTexture(1, 1, 1, 0.05)
	local moreCard = Card(6 * ROW_H + 8)
	moreBtn:SetScript("OnClick", function() moreOpen = not moreOpen Relayout() end)
	local function NotCamera() return not CameraPicked() end
	local first = DetailRow(moreCard, 1, L["Music"])
	first.line:Hide()
	Switch(first, "deathSong", L["Music"], L["A song of its own plays while the camera does."], -12, NotCamera, CameraChanged, false)
	local moreRows = { first, DetailRow(moreCard, 2, L["CineMode"]), DetailRow(moreCard, 3, L["Wait for boss fights to end"]),
		DetailRow(moreCard, 4, L["Not with a soulstone or Reincarnation"]), DetailRow(moreCard, 5, L["Exit camera button"]),
		DetailRow(moreCard, 6, L["Gray screen on death"], nil, "Button") }
	local cineRow = moreRows[2] -- (only with Start in CineMode off: ns.PlaceCineRow)
	Switch(cineRow, "deathCine", L["CineMode"],
		L["CineMode comes on while the camera plays."], -12, NotCamera, CameraChanged, false)
	Switch(moreRows[3], "deathAfterBoss", L["Wait for boss fights to end"],
		L["If you die in a boss fight, nothing shows until it ends."], -12)
	Switch(moreRows[4], "deathOffWithSelfRes",
		L["Not with a soulstone or Reincarnation"], L["Nothing shows when you can come back yourself, like with a soulstone."], -12)
	Switch(moreRows[5], "deathExitButton", L["Exit camera button"],
		L["Adds a button under the release popup to get your own view back."], -12, NotCamera)
	Goes(moreRows[6], L["Graphics Boost"], function() ns.OpenOptions("Graphics+") end)

	-- What each row says at its right, and which are dimmed.
	local function Values()
		local on = PageOn()
		camera.value:SetText(not HasCameras and L["Cameras aren't loaded"]
			or (not ns.PageOn("cameraModes") or ns.AutoPageOff("cameraScenes")) and L["Cameras are off"] or "")
		bannerRow.value:SetText(NoCards() and L["Card Vision is off"] or DB().cardDeathOn
			and (DB().deathBannerStyle == "wasted" and L["wasted"] or ns.DeathBannerWords()) or "")
		for _, row in ipairs(rows) do row.text:SetFontObject(on and "GameFontHighlight" or "GameFontDisable") end
		dark.sub:SetAlpha(Dark() and 1 or 0.45)
		camera.sub:SetAlpha(Camera() and 1 or 0.45)
		bannerRow.sub:SetAlpha(Banner() and 1 or 0.45)
		if where then
			where.value:SetText(ns.SceneWhereWords("Death"))
			where.sub:SetAlpha(Camera() and 1 or 0.45)
			whereChips.fit()
		end
		moreCard:SetAlpha(on and 1 or 0.45)
		if ns.PlaceCineRow(moreCard, moreRows, cineRow, ROW_H) then Fit() end
	end
	function Relayout()
		-- (Your words: a row only while Custom is picked.)
		local own = DB().deathBannerStyle == "custom"
		ownRow:SetShown(own)
		look:SetPoint("TOPLEFT", bannerRow.sub, "TOPLEFT", 4, -(4 + (own and 2 or 1) * ROW_H))
		look:SetPoint("TOPRIGHT", bannerRow.sub, "TOPRIGHT", -4, -(4 + (own and 2 or 1) * ROW_H))
		bannerRow.sub:SetHeight((own and 3 or 2) * ROW_H + 8)
		if where then where.sub:SetHeight(whereChips.fit() + 8) end
		local y = 4
		for _, row in ipairs(rows) do
			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", card, "TOPLEFT", 4, -y)
			y = y + ROW_H
			local here = open == row.id
			row.opened:SetShown(here)
			row.chev:SetText(here and "v" or ">")
			row.sub:SetShown(here)
			if here then
				row.sub:ClearAllPoints()
				row.sub:SetPoint("TOPLEFT", card, "TOPLEFT", 0, -y)
				y = y + row.sub:GetHeight()
			end
		end
		card:SetHeight(y + 4)
		moreBtn:ClearAllPoints()
		moreBtn:SetPoint("TOPLEFT", card, "BOTTOMLEFT", 0, -10)
		moreBtn.words:SetText((moreOpen and "- " or "+ ") .. L["More"])
		moreCard:SetShown(moreOpen)
		moreCard:ClearAllPoints()
		moreCard:SetPoint("TOPLEFT", moreBtn, "BOTTOMLEFT", 0, -4)
		kit.Refresh()
		Fit()
	end
	-- (The page's own redraw, with every other control's: a setting changed here or anywhere.)
	picture.Refresh = function() Values() PaintStill() end
	kit.AddControl(picture)
	ns.ShowMeListen(function()
		for _, eye in ipairs(eyes) do eye:Update() end
		if camera.Hover then camera.Hover() end
	end)
	content:HookScript("OnHide", function()
		for _, eye in ipairs(eyes) do if eye.running then ns.StopShowMe() break end end
		StopPlaying()
	end)
	stack:Continue(card, "label")

	ns.DeathVisionPageTest = { -- (the tests' reads and clicks)
		Open = function(which) open = which Relayout() end,
		OpenMore = function(on) moreOpen = on and true or false Relayout() end,
		Control = function(key) return controls[key] end,
		Play = function() ns.ShowMe("death_picture", nil, true) end,
		State = function()
			return { open = open, more = moreCard:IsShown(), cine = cineRow:IsShown(), moreHeight = moreCard:GetHeight(),
				height = card:GetHeight(), playing = playing ~= nil,
				loop = player:IsShown(), camera = camera.value:GetText(), banner = bannerRow.value:GetText(),
				bannerShown = banner:IsShown(), own = ownRow:IsShown(), scene = scene:GetTexture() }
		end }
	Relayout()
	canvas:SetScript("OnShow", kit.PageShown(Relayout, content))
	end
	ns.LazyPageBody(canvas, "Death Vision", MakeBody)
	canvas:Hide()
	kit.RegisterSubpage(canvas, "Death Vision")
end
end) -- (ns.Module "visions")
