-- Teleport Vision: while you cast your Hearthstone, Astral Recall or a
-- teleport (DepartCast.lua's ns.departCast), a portal's glowing rim closes in round
-- you over the cast, brighter and turning quicker as it fills, spiral arms
-- turning the other way inside it and motes spiraling in. Gone: a flash as
-- you're whisked away. Cancelled: it opens back out and fades. Black edges close
-- in with it, the frames on its list fade out, and the camera spins round you
-- and zooms in (CameraRows.lua's PageCast: this page's Camera switch). In your
-- spec's colour (its Vitals Vision theme's glow), or one of your own. Its page
-- is at the bottom (2026-12-24: Tools/teleport-vision-menu-plan.md).

local ADDON_NAME, ns = ...
local CreateFrame, _, C_Timer = ns.TimedFile("Atmosphere/TeleportVision.lua")
ns.Module("visions", function() -- (the rest of this file: only with Visions loaded, Modules.lua)
local L = ns.L

local DEFAULTS = ns.DEFAULTS
DEFAULTS.teleportVision = false        -- at all (its page's switch)
DEFAULTS.teleportVisionPortal = true   -- the portal itself (off: the page's other parts without it)
DEFAULTS.teleportVisionColor = "spec"  -- "spec" (Auto: your spec's Vitals theme's: ThemeColor), a theme's key, or "custom"
DEFAULTS.teleportVisionOldColors = false -- a player from before the portals had colors of their own: as they were, till a color's picked
DEFAULTS.teleportVisionR = 0.55
DEFAULTS.teleportVisionG = 0.45
DEFAULTS.teleportVisionB = 1
DEFAULTS.teleportVisionAlpha = 1       -- how strong at the end of the cast
DEFAULTS.teleportVisionMotes = true    -- motes spiraling in
DEFAULTS.teleportVisionDark = 1        -- the world darkened outside the rim (0: not at all)
DEFAULTS.teleportVisionClouds = true   -- clouds swirling round outside the rim, in a deep shade of its color
DEFAULTS.teleportVisionEdges = true    -- black edges closing in with the portal
DEFAULTS.teleportVisionEdgeReach = 0.35 -- how far in (share of the screen) they come as the cast fills
DEFAULTS.teleportVisionEdgeAlpha = 1    -- how dark they get
DEFAULTS.teleportVisionEdgeClose = 0    -- seconds before the cast ends that they close over the whole screen (0: never)
DEFAULTS.teleportVisionHideCast = true  -- your cast bar faded out (over CAST_FADE seconds) while it shows: the portal is the cast's progress
DEFAULTS.teleportVisionFadeTooltip = true -- ...and the tooltip, the same way

local ART = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Textures\\LowHealth\\"
local RIM = 0.43           -- where the ring texture's rim is (a share of its half-width)
local RIM_OUT = 1.25       -- the rim's distance from the middle as the cast starts (shares of the way to a corner)...
local RIM_IN = 0.45        -- ...and as it ends: round you
local GONE_TIME = 1.6      -- seconds it takes to clear as you go...
local BLACK_HOLD = 0.6     -- ...the first of them all black (with Black edges): the ring shrinking into you under it
local CANCEL_TIME = 0.8    -- seconds it takes to open back out and fade
local TEST_TIME = 8        -- seconds the page's test cast takes
local SKIP_FADE = 0.4      -- seconds a test started part way through fades in over
local MAX_MOTES = 16

-- A stage: the frame a portal is drawn in and its pieces. Two at most: the screen's, and the settings
-- page's picture (made with that page).
local screen
local test -- (the page's pretend cast: { startAt, endsAt, shownAt, quiet })

local function MakeStage(frame)
	local s = { frame = frame, motes = {}, ringTurn = 0, armsTurn = 0 }
	-- (Under the ring: the world darkened outside it, then clouds swirling round.)
	s.shade = frame:CreateTexture(nil, "BACKGROUND")
	s.shade:SetTexture(ART .. "RingShade", "CLAMP", "CLAMP") -- (its dark edge carries on past it)
	s.shade:SetAllPoints(frame)
	s.shade:SetBlendMode("BLEND")
	-- (Black edges over the shade, under the clouds and ring: Tint.lua's vignette.)
	s.edges = ns.CreateVignette(frame)
	for _, piece in pairs(s.edges) do piece:SetDrawLayer("BACKGROUND", 1) end
	-- (...and, at the last moment, black over the whole screen, all of it: under the flash only.)
	s.blackout = frame:CreateTexture(nil, "OVERLAY", nil, 2)
	s.blackout:SetAllPoints(frame)
	s.blackout:SetColorTexture(0, 0, 0, 1)
	s.blackout:Hide()
	s.clouds = frame:CreateTexture(nil, "BORDER")
	s.clouds:SetTexture(ART .. "Vortex")
	s.clouds:SetBlendMode("BLEND")
	s.clouds:SetPoint("CENTER")
	s.ring = frame:CreateTexture(nil, "ARTWORK")
	s.ring:SetTexture(ART .. "Ring")
	s.ring:SetBlendMode("ADD")
	s.ring:SetPoint("CENTER")
	s.arms = frame:CreateTexture(nil, "ARTWORK", nil, -1)
	s.arms:SetTexture(ART .. "Swirl")
	s.arms:SetBlendMode("ADD")
	s.arms:SetPoint("CENTER")
	s.flash = frame:CreateTexture(nil, "OVERLAY", nil, 1) -- (under the blackout: the black takes over, the flash with it)
	s.flash:SetAllPoints(frame)
	s.flash:SetTexture(ART .. "GlowGlow")
	s.flash:SetBlendMode("ADD")
	for i = 1, MAX_MOTES do
		local tex = frame:CreateTexture(nil, "OVERLAY", nil, 1)
		tex:SetTexture(ART .. "Mote")
		tex:SetBlendMode("ADD")
		tex:Hide()
		s.motes[i] = { tex = tex }
	end
	return s
end
local function ClearMotes(s)
	for _, mote in ipairs(s.motes) do mote.born = nil mote.tex:Hide() end
end

local function Create()
	local frame = CreateFrame("Frame", nil, UIParent)
	ns.CoverWorld(frame)
	frame:SetFrameStrata("BACKGROUND")
	frame:SetFrameLevel(2)
	frame:EnableMouse(false)
	ns.AddOverlay(frame) -- (shown with the UI hidden too)
	screen = MakeStage(frame)
	frame:Hide()
end

-- Themes whose portal has a color of its own (the user, 2026-12-24): their glow is made for a dark screen
-- edge, so as a portal it was too dim, wrong for the spec, or another spec's. The rest: PORTAL_GLOWS, else
-- the theme's glow.
local PORTAL_COLORS = {
	blood = { 1, 0.1, 0.1 }, wounds = { 1, 0.1, 0.1 }, claws = { 0.95, 0.15, 0.1 }, bruise = { 0.85, 0.1, 0.22 },
	shadow = { 0.5, 0.32, 0.8 }, thorns = { 0.4, 0.7, 0.15 }, agony = { 0.6, 0.2, 0.75 }, felfire = { 1, 0.4, 0.12 },
	storm = { 0.3, 0.45, 1 }, water = { 0.15, 0.8, 0.75 }, prowl = { 1, 0.55, 0.1 },
}
-- The glows from before Vitals Vision's themes were redrawn (2026-12-24), so no portal changed with them.
-- (Prowl's: Claws', Feral's theme then.)
local PORTAL_GLOWS = {
	claws = { 0.5, 0.05, 0.05 }, prowl = { 0.5, 0.05, 0.05 }, shield = { 1, 0.8, 0.5 }, lonewolf = { 0.85, 0.9, 1 },
	thorns = { 0.8, 0.1, 0 }, shadow = { 0.3, 0.2, 0.4 }, ward = { 0.8, 0.9, 1 }, feathers = { 1, 0.97, 0.88 },
	void = { 0.6, 0.2, 1 }, storm = { 0.7, 0.8, 1 }, gale = { 0.6, 0.8, 1 }, frost = { 0.7, 0.9, 1 },
	agony = { 0.5, 1, 0.2 }, eclipse = { 0.78, 0.75, 1 }, decay = { 0.6, 0.7, 0.2 }, mist = { 0.6, 1, 0.8 },
	souls = { 0.5, 1, 0.3 }, devour = { 0.6, 0.3, 1 }, bear = { 0.9, 0.3, 0.2 }, outlaw = { 1, 0.75, 0.4 },
}
local NO_THEME = { 0.55, 0.45, 1 }

-- A theme's portal color. One the player changed or made (older versions' theme editor): its own glow.
local function ThemeColor(key, old)
	local theme = key and ns.LOW_HEALTH_THEME and ns.LOW_HEALTH_THEME[key]
	if not theme then return NO_THEME end
	if not (theme.edited or theme.mine) then
		local color = not old and PORTAL_COLORS[key] or PORTAL_GLOWS[key]
		if color then return color end
	end
	return theme.glow or theme.flash or NO_THEME
end
ns.TeleportThemeColor = ThemeColor -- (Tools/offline/teleportcolors.lua)

-- Its colour: your spec's Vitals Vision theme's (ThemeColor), or yours.
local function Color(db, cast)
	if db.teleportVisionColor == "custom" and not (cast and cast.themeKey) then
		return db.teleportVisionR, db.teleportVisionG, db.teleportVisionB
	end
	-- (The color reel's: that spec's theme, whatever yours is; else the one picked, else Auto's.)
	local picked = db.teleportVisionColor ~= "spec" and db.teleportVisionColor ~= "custom" and db.teleportVisionColor
	local key = cast and cast.themeKey or picked or ns.LowHealthAutoTheme and ns.LowHealthAutoTheme()
	-- (The color reel's: always the new ones.)
	local reeled = cast and cast.themeKey
	local color = ThemeColor(key, not reeled and db.teleportVisionOldColors)
	return color[1], color[2], color[3]
end

-- A cast whose end never came in (the event lost, with no loading screen to
-- end it: Diagnostics.lua's ns.OnLoadingScreen): over once it's LOST_AFTER
-- seconds past its end and you're not casting, opening back out as if
-- cancelled. Held at full for good before, your tooltips and cast bar faded
-- out with it. Audit 2026-11-25.
local LOST_AFTER = 1.5
local function Settle(cast)
	if cast and not cast.done and cast.endsAt and GetTime() > cast.endsAt + LOST_AFTER
		and not ns.Flag(UnitCastingInfo("player")) then
		cast.done, cast.doneAt = "cancelled", GetTime()
	end
	return cast
end

-- The cast to show: the page's test, or yours, with the page on. (It waited for the tele camera's scene
-- to play too, till 2026-12-24: no camera, no portal, though its switch said on. B63.)
local function Cast()
	if test then return test end
	local cast = Settle(ns.departCast)
	if cast and ns.Setting("teleportVision") then
		local db = ns.GetDB()
		if db.teleportVisionPortal or db.teleportVisionEdges then return cast end
	end
end

local function Mote(s, now, r, g, b)
	for _, mote in ipairs(s.motes) do
		if not mote.born then
			mote.born, mote.life = now, 2 + math.random() * 1.5
			mote.turn, mote.out = math.random() * 2 * math.pi, 0.8 + math.random() * 0.4
			mote.size = 0.012 + math.random() * 0.016
			mote.tex:SetVertexColor(r, g, b, 0)
			return
		end
	end
end

-- The tests' timer (the page's test and the color reel): the seconds left on the
-- pretend cast in the middle of the screen, and when the black takes over, so
-- its timing can be judged without casting for real.
local timer
local function Timer(text)
	if not timer then
		local holder = CreateFrame("Frame", nil, UIParent)
		ns.CoverWorld(holder)
		holder:SetFrameStrata("TOOLTIP")
		holder:EnableMouse(false)
		ns.AddOverlay(holder)
		timer = holder:CreateFontString(nil, "OVERLAY", "GameFont_Gigantic")
		timer:SetPoint("CENTER", 0, -40)
		timer:SetShadowOffset(2, -2)
	end
	timer:SetText(text or "")
	timer:GetParent():SetShown(text ~= nil)
end

-- A stage drawn at now for cast. Its size: width and height, corner (its middle to a corner, what the
-- portal is sized by), cover (the least the clouds and arms reach, the picture's: nil on screen).
-- Gives false once the cast is over and nothing is left to draw. (Every frame while one shows; no garbage.)
local GREY = 0.62
local function Draw(s, cast, now, width, height, corner, cover)
	s.lastAt = s.lastAt or now
	local spent = now - s.lastAt
	s.lastAt = now
	local db = ns.GetDB()
	-- How far through (0-1), and what's after: closing out as it's gone or cancelled.
	local p, alpha, rim, flashAlpha, fadeOut = 0, 0, RIM_OUT, 0, 1
	if cast then
		local span = math.max(0.5, cast.endsAt - cast.startAt)
		p = math.min(1, math.max(0, ((cast.doneAt or now) - cast.startAt) / span))
		rim = RIM_OUT + (RIM_IN - RIM_OUT) * p * p * (3 - 2 * p)
		alpha = 0.25 + 0.75 * p ^ 1.5
		if cast.shownAt then alpha = alpha * math.min(1, (now - cast.shownAt) / SKIP_FADE) end
		if cast.done == "gone" then
			local since = now - cast.doneAt
			rim = rim * math.max(0, 1 - since / BLACK_HOLD) -- (shrinking into you as you go)
			flashAlpha = math.max(0, 1 - since / BLACK_HOLD) * 0.8
			-- (All of it held while the black holds, then clearing: not all at once at the end.)
			fadeOut = since < BLACK_HOLD and 1 or math.max(0, 1 - (since - BLACK_HOLD) / (GONE_TIME - BLACK_HOLD))
			alpha = alpha * fadeOut
			if since >= GONE_TIME then cast = nil end
		elseif cast.done == "cancelled" then
			local t = (now - cast.doneAt) / CANCEL_TIME
			rim = rim + (RIM_OUT - rim) * math.min(1, t)
			alpha = alpha * math.max(0, 1 - t)
			if t >= 1 then cast = nil end
		end
	end
	if not cast then
		ClearMotes(s)
		s.lastAt = nil
		return false
	end
	local portal = db.teleportVisionPortal
	local lit = portal and alpha * db.teleportVisionAlpha or alpha -- (the edges go by its strength too, while it's on)
	alpha = alpha * db.teleportVisionAlpha
	local r, g, b = Color(db, cast)
	if not portal then
		-- (Off: nothing of it on screen; in the picture, faint and grey.)
		r, g, b = GREY, GREY, GREY
		alpha, flashAlpha = cover and alpha * 0.22 or 0, 0
	end
	-- The ring: quicker as the cast fills; the arms the other way, inside it.
	s.ringTurn = (s.ringTurn + spent * (4 + 20 * p) / 60 * 2 * math.pi) % (2 * math.pi)
	s.armsTurn = (s.armsTurn - spent * (6 + 30 * p) / 60 * 2 * math.pi) % (2 * math.pi)
	local half = math.max(1, corner * rim / RIM)
	-- The shade: the whole screen, its clear middle's edge on the rim (by its
	-- coordinates, as its texture's edge carries on past it).
	local dark = db.teleportVisionDark * math.min(1, alpha * 1.3) * fadeOut
	if dark > 0 then
		-- (Not below a tenth of the way: as you go the rim shrinks to nothing, and the
		-- coordinates grew past what the game takes: "TexCoord out of range".)
		local shadeHalf = corner * math.max(rim, 0.05) / 0.47
		local across, down = 0.5 * width / shadeHalf, 0.5 * height / shadeHalf
		s.shade:SetTexCoord(0.5 - 0.5 * across, 0.5 + 0.5 * across, 0.5 - 0.5 * down, 0.5 + 0.5 * down)
		s.shade:SetVertexColor(r * 0.12, g * 0.12, b * 0.12, math.min(1, dark))
		s.shade:Show()
	else
		s.shade:Hide()
	end
	-- The black edges: in from the screen's edges as the cast fills (a third of the
	-- way at the end), all the way as you go, fading with the flash.
	-- Its last moments (Closing time before the end): they close over the whole
	-- screen, black, until you're gone; then it fades with the flash.
	if db.teleportVisionEdges then
		local reach = 0.06 + (db.teleportVisionEdgeReach - 0.06) * p * p * (3 - 2 * p)
		local close = 0
		if cast.done == "gone" then
			close = 1
		elseif not cast.done and db.teleportVisionEdgeClose > 0 then
			local left = cast.endsAt - now
			close = math.max(0, math.min(1, 1 - left / db.teleportVisionEdgeClose))
			close = close * close * (3 - 2 * close)
		end
		reach = reach + (0.5 - reach) * close
		local edgeAlpha = db.teleportVisionEdgeAlpha * math.min(1, (0.35 + 0.65 * math.max(p, close))
			* math.min(1, lit * 2 + close)) * fadeOut
		ns.SetVignette(s.edges, reach, math.min(1, edgeAlpha), 0, 0, 0, width, height)
		s.blackout:SetAlpha(math.min(1, (db.teleportVisionEdgeAlpha + (1 - db.teleportVisionEdgeAlpha) * close) * close
			* fadeOut))
		s.blackout:SetShown(close > 0)
	else
		ns.SetVignette(s.edges, 0, 0, 0, 0, 0, width, height)
		s.blackout:Hide()
	end
	-- The clouds: wound round outside the rim, turning with it, in a deep shade of its color.
	if db.teleportVisionClouds and alpha > 0 then
		local cloudHalf = math.max(1, cover or 0, corner * math.max(rim, 0.3) / 0.4)
		s.clouds:SetSize(cloudHalf * 2, cloudHalf * 2)
		s.clouds:SetRotation(s.ringTurn * 0.6)
		s.clouds:SetVertexColor(r * 0.5, g * 0.5, b * 0.5, math.min(1, alpha * 0.75))
		s.clouds:Show()
	else
		s.clouds:Hide()
	end
	s.ring:SetSize(half * 2, half * 2)
	s.ring:SetRotation(s.ringTurn)
	s.ring:SetVertexColor(r, g, b, math.min(1, alpha))
	local armsHalf = math.max(1, cover or 0, corner * math.max(rim, 0.2) / 0.36)
	s.arms:SetSize(armsHalf * 2, armsHalf * 2)
	s.arms:SetRotation(s.armsTurn)
	s.arms:SetVertexColor(r, g, b, math.min(1, alpha * 0.45 * p))
	s.flash:SetVertexColor(r + (1 - r) * 0.5, g + (1 - g) * 0.5, b + (1 - b) * 0.5, flashAlpha)
	-- Motes: more as it fills, winding in from the rim.
	local moving = db.teleportVisionMotes and alpha > 0
	if moving and not cast.done and math.random() < (2 + 6 * p) * spent then
		Mote(s, now, r, g, b)
	end
	for _, mote in ipairs(s.motes) do
		if mote.born then
			local t = (now - mote.born) / mote.life
			if t >= 1 or not moving then
				mote.born = nil
				mote.tex:Hide()
			else
				local dist = corner * rim * mote.out * (1 - 0.7 * t * t)
				local turn = mote.turn - 2 * math.pi * 0.5 * t
				local px = mote.size * height * (cover and 2 or 1)
				mote.tex:ClearAllPoints()
				mote.tex:SetPoint("CENTER", s.frame, "CENTER", dist * math.cos(turn), dist * math.sin(turn))
				mote.tex:SetSize(px, px)
				mote.tex:SetVertexColor(r, g, b, math.min(1, alpha * math.sin(math.pi * t)))
				mote.tex:Show()
			end
		end
	end
	return true
end

local function Update()
	local now, frame = GetTime(), screen.frame
	local cast = Cast()
	if test and not test.done and now >= test.endsAt then test.done, test.doneAt = "gone", now end
	local width, height = frame:GetWidth(), frame:GetHeight()
	local corner = 0.5 * math.sqrt(width * width + height * height)
	-- (No size yet: nothing to draw. Its sums divide by it, and the error the
	-- shade's coordinates gave would trip the loop's breaker, frozen on screen.)
	if corner ~= corner or corner < 1 then return end -- (corner ~= corner: NaN)
	local db = ns.GetDB()
	if not Draw(screen, cast, now, width, height, corner) then
		if timer then Timer(nil) end
		if test and test.done then test = nil end
		frame:Hide()
		return
	end
	-- (The test's timer: seconds left, the blackout marked as it starts.)
	if cast == test and not cast.quiet then
		local left = cast.endsAt - now
		if cast.done == "gone" then
			Timer("|cffaaaaaa" .. L["gone"] .. "|r")
		elseif cast.done then
			Timer(nil)
		elseif db.teleportVisionEdges and db.teleportVisionEdgeClose > 0 and left <= db.teleportVisionEdgeClose then
			Timer(("%.1f  |cffff6060%s|r"):format(math.max(0, left), L["blackout"]))
		else
			Timer(("%.1f"):format(math.max(0, left)))
		end
	elseif timer then
		Timer(nil)
	end
	-- (Coming up for a real cast: on the Why window's Recent tab.)
	if not frame:IsShown() and cast ~= test and ns.WhyMoment then
		ns.WhyMoment("vision", "page:Teleport Vision", L["Teleport Vision"], L["shown"], "on",
			L["A Hearthstone or teleport cast"], "Teleport Vision")
	end
	frame:Show()
end

-- Whether it's showing now (the Why window's Visions tab).
function ns.TeleportVisionShown()
	return screen ~= nil and screen.frame:IsShown() and true or false
end

-- (Its loop turned off for failing: the portal put away, motes, the test and
-- its timer with it, so it starts afresh as it's next wanted. Left, it stayed
-- on screen, frozen, till a reload. Audit 2026-11-25.)
local function Clear()
	test = nil
	if timer then Timer(nil) end
	if screen then
		screen.lastAt = nil
		ClearMotes(screen)
		screen.frame:Hide()
	end
end

local driver = CreateFrame("Frame")
-- (Runs only while Teleport Vision's on, a test plays, or it still shows:
-- no loop at all otherwise.)
ns.FeatureLoop(driver, function()
	if not ns.GetDB() then return end
	-- (Nothing to do with no cast, or one over a while: not every frame's work.)
	local cast = Cast()
	if not (cast and (not cast.done or GetTime() - cast.doneAt < GONE_TIME + CANCEL_TIME))
		and not (screen and screen.frame:IsShown()) then
		return
	end
	if not screen then Create() end
	Update()
end, function()
	if test ~= nil or (screen ~= nil and screen.frame:IsShown()) then return true end
	-- (On but no cast: no loop. It ran every frame with the page on, a cast
	-- or not. Woken by the cast's events, below. Tools/inert-plan.md.)
	local cast = ns.GetDB() and Cast()
	return cast and (not cast.done or GetTime() - cast.doneAt < GONE_TIME + CANCEL_TIME) and true or false
end, nil, Clear)

-- The frames on the page's Hidden while teleporting list (FrameHider.lua's "teleport": the cast bar
-- and the tooltip to start with), faded out over the cast's first CAST_FADE seconds, so you see it
-- start, then the portal is the progress. The bar sets itself back to full as a cast starts, so they
-- are set again each frame while it lasts. Cancelled: all put back at once. Gone: kept hidden while the
-- black and its clearing last (GONE_TIME), or the bar's finish flash showed on the black.
local CAST_FADE = 3 -- seconds they take to fade out
-- (What they're faded to now, a share of what they were; nil: not faded.)
local function FadeShare()
	local cast = Settle(ns.departCast)
	if not (cast and ns.GetDB() and ns.Setting("teleportVision")) then return nil end
	if cast.done == "gone" and GetTime() - cast.doneAt < GONE_TIME then
		return 0
	elseif cast.done then
		return nil
	end
	return math.max(0, 1 - (GetTime() - cast.startAt) / CAST_FADE)
end
-- (Runs only from a cast's start until they are back.)
local castFader = CreateFrame("Frame")
castFader:Hide()
-- (Its loop turned off for failing: all put back, as a cancel does, not left
-- faded out till a reload. Audit 2026-11-25.)
local function ClearCastFade()
	castFader:Hide()
	ns.FrameHider.Release("teleport")
end
ns.SetOnUpdate(castFader, function(self)
	local share = FadeShare()
	if share then
		ns.FrameHider.Hide("teleport", share)
	else
		ns.FrameHider.Release("teleport")
		self:Hide()
	end
end, ClearCastFade)
local castWatcher = CreateFrame("Frame")
for _, event in ipairs({ "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_SUCCEEDED",
	"UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_FAILED" }) do
	castWatcher:RegisterUnitEvent(event, "player")
end
-- (Next frame, after DepartCast.lua has noted the cast or its end: the portal's
-- loop asked again (it runs only with a cast to show), and the fader shown
-- for a teleport's cast. Made once, not a closure each cast.)
local function Soon()
	ns.WakeFeatureLoop(driver)
	if FadeShare() and #ns.FrameHider.ListOf("teleport") > 0 then castFader:Show() end
end
castWatcher:SetScript("OnEvent", function()
	-- (On but unchanged costs nothing, Tools/inert-plan.md. Off: nothing at all.)
	if ns.GetDB() and ns.Setting("teleportVision") then C_Timer.After(0, Soon) end
end)

-- The page's test: a pretend cast of TEST_TIME seconds (again: stop).
-- skip: seconds of it already gone as it starts (the welcome window's
-- demo: straight to the portal), faded in over SKIP_FADE. quiet: without
-- the timer in the middle (the page's, for timing its settings).
function ns.TestTeleportVision(skip, quiet)
	if test and not test.done then
		test.done, test.doneAt = "cancelled", GetTime()
		return
	end
	local now = GetTime()
	skip = math.max(0, math.min(TEST_TIME - 1, skip or 0))
	test = { startAt = now - skip, endsAt = now + TEST_TIME - skip, shownAt = skip > 0 and now or nil,
		quiet = quiet or nil }
	ns.WakeFeatureLoop(driver)
end
function ns.TeleportVisionTesting() return test ~= nil and not test.done end

-- /cine teleport colors [seconds]: every class and spec's color in turn, a
-- pretend cast each (4 seconds if not given), its class, spec and theme in the
-- middle of the screen, numbered, to record; again or off: stop.
local reel, reelLabel
local function StopReel()
	if reel then reel:Cancel() reel = nil end
	if reelLabel then reelLabel:GetParent():Hide() end
end
function ns.TeleportColorReel(arg)
	if reel or arg == "off" then
		StopReel()
		if test and not test.done then test.done, test.doneAt = "cancelled", GetTime() end
		ns.Print(L["Teleport Vision colors: stopped."])
		return
	end
	if not reelLabel then
		local holder = CreateFrame("Frame", nil, UIParent)
		ns.CoverWorld(holder)
		holder:SetFrameStrata("HIGH")
		holder:EnableMouse(false)
		ns.AddOverlay(holder)
		reelLabel = holder:CreateFontString(nil, "OVERLAY", "GameFont_Gigantic")
		reelLabel:SetPoint("CENTER", 0, 160)
		reelLabel:SetShadowOffset(2, -2)
		reelLabel.sub = holder:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
		reelLabel.sub:SetPoint("TOP", reelLabel, "BOTTOM", 0, -8)
	end
	-- (Every spec in the theme menu's order, each once.)
	local list = {}
	for _, class in ipairs(ns.LOW_HEALTH_MENU or {}) do
		local name = LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class[1]] or L[class[2]]
		local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class[1]]
		for _, spec in ipairs(class[3]) do
			if spec[1] ~= "No talents yet" then
				local line = L[spec[1]] .. " " .. name
				if color then
					line = ("|cff%02x%02x%02x%s|r"):format(color.r * 255, color.g * 255, color.b * 255, line)
				end
				list[#list + 1] = { text = line, key = spec[2] }
			end
		end
	end
	local seconds = math.max(2, tonumber(arg) or 4)
	local at = 0
	local function Next()
		at = at + 1
		local entry = list[at]
		if not entry then
			StopReel()
			ns.Print(L["Teleport Vision colors: all %d shown."]:format(#list))
			return
		end
		local theme = ns.LOW_HEALTH_THEME[entry.key]
		reelLabel:SetText(entry.text)
		reelLabel.sub:SetText(("%d / %d " .. ns.DOT .. " %s (%s)"):format(at, #list, theme and L[theme.name] or entry.key, entry.key))
		reelLabel:GetParent():Show()
		local now = GetTime()
		test = { startAt = now, endsAt = now + seconds, themeKey = entry.key }
		ns.WakeFeatureLoop(driver)
	end
	Next()
	reel = C_Timer.NewTicker(seconds + GONE_TIME + 0.3, Next)
	ns.Print(L["Teleport Vision colors: %d specs, %d seconds each (/cine teleport colors again to stop)."]:format(
		#list, seconds))
end

-- (Its icon's tooltip in the Visions hub: an easter egg. An L key, looked up as it shows.)
ns.TILE_TOOLTIPS = ns.TILE_TOOLTIPS or {}
ns.TILE_TOOLTIPS["Teleport Vision"] = "Tele Vision (Rules the Nation)"

-- The page (Visions, World), as Tools/teleport-vision-menu-mock.html draws it: the portal's picture, one card
-- of four rows (Portal, Screen edge, Camera, Hidden while teleporting; one open at a time), + More.
-- The picture is drawn once as anything on the page changes; its eye plays the whole cast in it.
function ns.CreateTeleportVisionPanel(kit)
	local canvas, content = kit.CreateScrollPage()
	local title = kit.Label(content, "GameFontNormalLarge", L["Teleport Vision"])
	title:SetPoint("TOPLEFT", 16, -16)
	local spot = CreateFrame("Frame", nil, content)
	spot:SetSize(1, 18)
	spot:SetPoint("LEFT", title, "RIGHT", 1, 0)
	content.pageHelp, content.pageTitle = spot, title
	local function CameraChanged() if ns.CameraRowsChanged then ns.CameraRowsChanged() end end
	local switch = kit.PageSwitch(content, "teleportVision", L["Enable Page"],
		L["Shows a glowing portal around you as you cast a teleport."], title, CameraChanged)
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
	local function PageOn() return ns.PageSetting("teleportVision") and true or false end
	local function Fit() if ns.GRID_KIT and ns.GRID_KIT.FitContentHeight then ns.GRID_KIT.FitContentHeight(content) end end

	-- The picture: the portal at half the size it'd have there, so its whole rim shows.
	local picture = Card(CARD_H, { 0.085, 0.1, 0.115 }, { 1, 1, 1, 0.07 }, 14)
	stack:Add(picture, "label", 2)
	if picture.SetClipsChildren then picture:SetClipsChildren(true) end
	local glow = picture:CreateTexture(nil, "BACKGROUND", nil, 2)
	glow:SetTexture(ns.TEXTURES .. "SoftGlow")
	glow:SetPoint("TOPLEFT", picture, "TOPLEFT", 90, -4)
	glow:SetPoint("BOTTOMRIGHT", picture, "BOTTOMRIGHT", -90, 4)
	glow:SetVertexColor(0.45, 0.58, 0.66, 0.32)
	local fx = CreateFrame("Frame", nil, picture)
	fx:SetAllPoints()
	local stage = MakeStage(fx)
	if fx.CreateMaskTexture then
		-- (Everything cut to the card's rounded shape; the ring to a soft disc too, its square's faint edge shows this small.)
		local card, disc = fx:CreateMaskTexture(), fx:CreateMaskTexture()
		card:SetAllPoints(fx)
		card:SetTexture(ns.TEXTURES .. "PortalCard", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		disc:SetAllPoints(stage.ring)
		disc:SetTexture(ns.TEXTURES .. "PortalDisc", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		for _, tex in ipairs({ stage.shade, stage.clouds, stage.arms, stage.ring, stage.flash, stage.blackout }) do
			tex:AddMaskTexture(card)
		end
		for _, tex in pairs(stage.edges) do tex:AddMaskTexture(card) end
		stage.ring:AddMaskTexture(disc)
	end
	local COVER = 0.5 * math.sqrt(CARD_W * CARD_W + CARD_H * CARD_H)
	local STILL = 0.8 -- (how far through the still picture is)
	local playing -- (the pretend cast its eye plays)
	local function Paint(now, cast)
		fx:SetShown(PageOn())
		if not PageOn() then return true end
		return Draw(stage, cast, now, CARD_W, CARD_H, COVER * 0.5, COVER)
	end
	local still = {}
	local function PaintStill()
		if playing then return end
		local now = GetTime()
		still.startAt, still.endsAt = now - STILL * TEST_TIME, now + (1 - STILL) * TEST_TIME
		stage.lastAt = nil
		for i, mote in ipairs(stage.motes) do
			mote.born = i <= 9 and now - 1.2 or nil
			mote.life, mote.turn, mote.out, mote.size = 2.6, i * 0.7, 0.8 + i % 4 * 0.1, 0.014 + i % 3 * 0.005
			if not mote.born then mote.tex:Hide() end
		end
		Paint(now, still)
	end
	local player = CreateFrame("Frame", nil, picture) -- (its loop: only while the eye plays)
	player:Hide()
	local function StopPlaying()
		if not playing then return end
		playing = nil
		player:Hide()
		PaintStill()
	end
	ns.SetOnUpdate(player, function()
		local now = GetTime()
		if playing and not playing.done and now >= playing.endsAt then playing.done, playing.doneAt = "gone", now end
		if not playing or not Paint(now, playing) then StopPlaying() end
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
	local pictureEye = Eye(picture, "teleport_picture", L["Teleport Vision"], L["Plays a whole cast in the picture."], {
		seconds = TEST_TIME + GONE_TIME + 0.2,
		start = function()
			local now = GetTime()
			ClearMotes(stage)
			stage.lastAt = nil
			playing = { startAt = now, endsAt = now + TEST_TIME }
			player:Show()
		end,
		running = function() return playing ~= nil end,
		stop = StopPlaying })
	if pictureEye then
		pictureEye:SetPoint("TOPRIGHT", picture, "TOPRIGHT", -14, -12)
		pictureEye:SetFrameLevel(fx:GetFrameLevel() + 5)
	end

	-- The rows.
	local card = Card(4 * ROW_H + 8)
	stack:Add(card, "label", 2)
	local rows, open = {}, nil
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
	local function DetailRow(parent, n, label, at)
		local row = CreateFrame("Frame", nil, parent)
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
	local function Switch(row, key, label, tip, right, greyed, onChange)
		local sw = CreateFrame("Button", nil, row)
		ns.MakeSwitchLook(sw, 36, 18)
		sw:SetPoint("RIGHT", row, "RIGHT", right, 0)
		sw:SetFrameLevel(row:GetFrameLevel() + 2)
		sw.settingKey, sw.searchLabel = key, label
		function sw:Refresh()
			ns.PaintSwitchLook(self, DB()[key] and true or false, not PageOn() or (greyed and greyed()) or false)
		end
		sw:SetScript("OnClick", function()
			if greyed and greyed() then return end
			DB()[key] = not DB()[key]
			if onChange then onChange(DB()[key]) end
			kit.Refresh()
		end)
		kit.AddControl(sw)
		kit.RecordKey(content, key)
		if tip then kit.Tooltip(sw, tip) end
		controls[key] = sw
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
	local IN = 28 -- (a sub row's name, in from the rows')
	local function SliderIn(sub, n, key, label, minV, maxV, step, fmt, scale, tip, test)
		local row = DetailRow(sub, n, label, IN)
		local slider = kit.Slider(content, key, "", minV, maxV, step, fmt, scale, PaintStill)
		slider.valueOnly = true
		slider.searchLabel = label
		slider:SetParent(row)
		slider:SetWidth(200)
		slider:SetPoint("LEFT", row, "LEFT", 230, 0)
		slider.title:ClearAllPoints()
		slider.title:SetPoint("LEFT", slider, "RIGHT", 12, 0)
		slider:SetFrameLevel(row:GetFrameLevel() + 2)
		kit.Tooltip(slider, tip)
		kit.GreyUnless(slider, test)
		controls[key] = slider
	end

	-- Portal: its color, strength, darkness, clouds and motes.
	local function Portal() return PageOn() and DB().teleportVisionPortal end
	local portal = Main("portal", L["Portal"])
	Switch(portal, "teleportVisionPortal", L["Portal"], L["The glowing rim that closes in around you as you cast."], -36)
	local sub = Sub(portal, 5)
	-- Color: like Vitals Vision's theme menu. Auto (your class and spec's, as
	-- they change), any class and spec's, or your own (the swatch beside it).
	local function ClassName(class)
		local name = LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class[1]] or L[class[2]]
		local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class[1]]
		if color then name = ("|cff%02x%02x%02x%s|r"):format(color.r * 255, color.g * 255, color.b * 255, name) end
		return name
	end
	local function ThemeName(key)
		local theme = key and ns.LOW_HEALTH_THEME and ns.LOW_HEALTH_THEME[key]
		return theme and L[theme.name] or tostring(key)
	end
	local function AutoText()
		return L["Auto"] .. ": " .. ThemeName(ns.LowHealthAutoTheme and ns.LowHealthAutoTheme())
	end
	local function ColorName()
		local value = DB().teleportVisionColor
		return value == "spec" and AutoText() or value == "custom" and L["Your own color"] or ThemeName(value)
	end
	local colorRow = DetailRow(sub, 1, L["Color"], IN)
	local swatch = CreateFrame("Button", nil, colorRow)
	local picker = kit.Dropdown(content, "teleportVisionColor", function()
		local list = { { value = "spec", text = AutoText() } }
		for _, class in ipairs(ns.LOW_HEALTH_MENU or {}) do
			for _, spec in ipairs(class[3]) do
				if spec[1] ~= "No talents yet" then
					list[#list + 1] = { value = spec[2], text = L[spec[1]] .. " " .. ClassName(class) .. ": " ..
						ThemeName(spec[2]) }
				end
			end
		end
		list[#list + 1] = { value = "custom", text = L["Your own color"] }
		return list
	end, 230, PaintStill)
	if picker then
		picker:SetParent(colorRow)
		picker:SetPoint("LEFT", colorRow, "LEFT", 230, 0)
		picker:SetFrameLevel(colorRow:GetFrameLevel() + 2)
		kit.Tooltip(picker, L["The portal's color: your class and spec's, any class's, or your own."])
		kit.GreyUnless(picker, Portal)
		controls.teleportVisionColor = picker
	end
	if picker and picker.SetupMenu then
		picker:SetupMenu(function(_, root)
			local function Picked(value) return DB() and DB().teleportVisionColor == value end
			local function Pick(value)
				DB().teleportVisionColor = value
				DB().teleportVisionOldColors = false -- (a color picked, Auto too: the new ones)
				kit.Refresh()
			end
			root:CreateRadio(AutoText(), function() return Picked("spec") end, function() Pick("spec") end)
			ns.MenuDivider(root)
			for _, class in ipairs(ns.LOW_HEALTH_MENU or {}) do
				local menu = root:CreateButton(ClassName(class))
				for _, spec in ipairs(class[3]) do
					local key = spec[2]
					if spec[1] ~= "No talents yet" then
						menu:CreateRadio(L[spec[1]] .. ": " .. ThemeName(key), function() return Picked(key) end,
							function() Pick(key) end)
					end
				end
			end
			ns.MenuDivider(root)
			root:CreateRadio(L["Your own color"], function() return Picked("custom") end, function() Pick("custom") end)
		end)
	end
	-- (Its swatch: shown for your own color only.)
	swatch:SetSize(18, 18)
	swatch:SetPoint("LEFT", colorRow, "LEFT", 474, 0)
	swatch:SetFrameLevel(colorRow:GetFrameLevel() + 2)
	swatch.edge = swatch:CreateTexture(nil, "BACKGROUND")
	swatch.edge:SetAllPoints()
	swatch.edge:SetColorTexture(0.6, 0.6, 0.6, 1)
	swatch.color = swatch:CreateTexture(nil, "ARTWORK")
	swatch.color:SetPoint("TOPLEFT", 2, -2)
	swatch.color:SetPoint("BOTTOMRIGHT", -2, 2)
	kit.Tooltip(swatch, L["Your own color for it."])
	function swatch:Refresh()
		local db = DB()
		self:SetShown(db.teleportVisionColor == "custom")
		self.color:SetColorTexture(db.teleportVisionR, db.teleportVisionG, db.teleportVisionB, 1)
	end
	swatch:SetScript("OnClick", function()
		local db = DB()
		kit.OpenColorPicker(db.teleportVisionR, db.teleportVisionG, db.teleportVisionB, function(r, g, b)
			db.teleportVisionR, db.teleportVisionG, db.teleportVisionB = r, g, b
			kit.Refresh()
		end)
	end)
	kit.AddControl(swatch)
	for _, key in ipairs({ "teleportVisionR", "teleportVisionG", "teleportVisionB", "teleportVisionOldColors" }) do kit.RecordKey(content, key) end
	SliderIn(sub, 2, "teleportVisionAlpha", L["Strength"], 0, 100, 5, "%d%%", 100,
		L["How strong it is as the cast ends (it starts faint)."], Portal)
	SliderIn(sub, 3, "teleportVisionDark", L["Darkness"], 0, 100, 5, "%d%%", 100,
		L["How dark the world gets outside the portal's rim, in a deep shade of its color."], Portal)
	local function NotPortal() return not DB().teleportVisionPortal end
	Switch(DetailRow(sub, 4, L["Swirling clouds"], IN), "teleportVisionClouds", L["Swirling clouds"],
		L["Clouds in its color swirl outside the rim, filling the screen."], -36, NotPortal)
	Switch(DetailRow(sub, 5, L["Motes spiraling in"], IN), "teleportVisionMotes", L["Motes spiraling in"],
		L["Motes in the portal's color drift in from the rim."], -36, NotPortal)

	-- Screen edge: the black edges.
	local function Edges() return PageOn() and DB().teleportVisionEdges end
	local edge = Main("edge", L["Screen edge"])
	Switch(edge, "teleportVisionEdges", L["Screen edge"], L["Black edges close in from the sides as the cast fills."], -36)
	sub = Sub(edge, 3)
	SliderIn(sub, 1, "teleportVisionEdgeReach", L["Edge reach"], 5, 50, 1, "%d%%", 100,
		L["How far in the black edges come as the cast fills (a share of the screen from each side)."], Edges)
	SliderIn(sub, 2, "teleportVisionEdgeAlpha", L["Edge darkness"], 0, 100, 5, "%d%%", 100,
		L["How dark the black edges get."], Edges)
	SliderIn(sub, 3, "teleportVisionEdgeClose", L["Blackout"], 0, 3, 0.1, "%.1f sec", 1,
		L["How long before the cast ends the screen goes fully black; 0 turns it off."], Edges)

	-- Camera: the Tele camera, played by this switch (CameraRows.lua).
	local function Camera() return PageOn() and DB().teleportVisionCamera end
	local function NotCamera() return not DB().teleportVisionCamera end
	local camera = Main("camera", L["Camera"])
	Switch(camera, "teleportVisionCamera", L["Camera"], L["The camera spins around you and moves in as you cast."], -36,
		nil, function(on)
			-- (A profile still playing a Departing scene of its own: this camera takes its place.)
			if on then DB().teleportVisionScene = false end
			CameraChanged()
		end)
	kit.RecordKey(content, "teleportVisionScene")
	local CAST = 10 -- (seconds its eye's pretend cast takes: a Hearthstone's)
	local cameraEye = ns.CameraTestStart and Eye(camera, "teleport_camera", L["Camera"], L["Plays the camera on your character."], {
		seconds = CAST + 0.5,
		start = function()
			ns.CameraTestStart("Tele Cam")
			ns.PretendDepartCast(CAST)
		end,
		running = function() return ns.manualCam == "tele" end,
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
	-- (Every setting the Tele camera has: Auto Cams leaves this camera to this page.)
	local function Zooms() return Camera() and DB().teleZoom end
	sub = Sub(camera, 7)
	Switch(DetailRow(sub, 1, L["Zoom in over the cast"], IN), "teleZoom", L["Zoom in over the cast"],
		L["The camera starts zooming in when the cast starts, and is still zooming in as you leave."], -36, NotCamera)
	SliderIn(sub, 2, "teleZoomClose", L["Zoom in to about"], 1.5, 20, 0.5, L["%.1f yards"], nil,
		L["The distance the zoom ends at as the cast finishes."], Zooms)
	SliderIn(sub, 3, "teleSpinAccel", L["Then speeds up by"], 0, 30, 1, L["%d° per sec, each sec"], nil,
		L["How fast the spin speeds up after the first half turn."], Camera)
	SliderIn(sub, 4, "teleSpinMax", L["Top speed"], 30, 360, 10, L["%d° per sec"], nil,
		L["The spin never goes faster than this."], Camera)
	SliderIn(sub, 5, "teleLevel", L["Bring the camera down"], -30, 80, 5, "%d°", nil,
		L["As it turns, the camera also drops toward the ground. Negative values raise it instead."], Camera)
	Switch(DetailRow(sub, 6, L["Turn back if you cancel"], IN), "teleReturn", L["Turn back if you cancel"],
		L["If you cancel the cast, the camera turns back to where it was."], -36, NotCamera)
	SliderIn(sub, 7, "teleZoomBackTime", L["If you cancel, zoom back out in"], 0.5, 3, 0.25, L["%.2f sec"], nil,
		L["How fast the camera zooms back out to your own distance if you cancel the cast."], Zooms)

	-- Hidden while teleporting: the frame hider's list, under the card.
	local hidden = Main("hidden", L["Hidden while teleporting"])
	for _, key in ipairs({ "teleportVisionHideCast", "teleportVisionFadeTooltip" }) do kit.RecordKey(content, key) end
	local hbox = ns.FrameHider.BuildList(content, "teleport", CARD_W, Fit)
	hbox:Hide()

	-- + More: the scene's two ticks.
	local moreOpen = false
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
	local moreCard = Card(2 * ROW_H + 8)
	moreBtn:SetScript("OnClick", function() moreOpen = not moreOpen Relayout() end)
	local more = DetailRow(moreCard, 1, L["Music"])
	more.line:Hide()
	Switch(more, "eventHearthMusic", L["Music"], L["Your music plays while the camera does."], -12, NotCamera, CameraChanged)
	local cineRow = DetailRow(moreCard, 2, L["CineMode"]) -- (only with Start in CineMode off: ns.PlaceCineRow)
	Switch(cineRow, "eventHearthCine", L["CineMode"],
		L["CineMode comes on while the camera plays."], -12, NotCamera, CameraChanged)
	local moreRows = { more, cineRow }

	-- What each row says at its right, and which are dimmed.
	local function Values()
		local on = PageOn()
		local names = {}
		for i, key in ipairs(ns.FrameHider.ListOf("teleport")) do names[i] = ns.FrameHider.LabelOf(key) end
		portal.value:SetText(DB().teleportVisionPortal and ColorName() or "")
		camera.value:SetText(DB().teleportVisionScene and not DB().teleportVisionCamera and L["Your own scene plays"]
			or not ns.ModuleLoaded("cameras") and L["Cameras aren't loaded"]
			or not ns.PageOn("cameraModes") and L["Cameras are off"] or "")
		hidden.value:SetText(#names > 0 and table.concat(names, ", ") or L["None"])
		for _, row in ipairs(rows) do
			row.text:SetFontObject(on and "GameFontHighlight" or "GameFontDisable")
			row.value:SetPoint("RIGHT", row, "RIGHT", row == camera and -124 or row == hidden and -36 or -90, 0)
		end
		portal.sub:SetAlpha(Portal() and 1 or 0.45)
		edge.sub:SetAlpha(Edges() and 1 or 0.45)
		camera.sub:SetAlpha(Camera() and 1 or 0.45)
		moreCard:SetAlpha(Camera() and 1 or 0.45)
		if ns.PlaceCineRow(moreCard, moreRows, cineRow, ROW_H) then Fit() end
	end
	function Relayout()
		local y = 4
		for _, row in ipairs(rows) do
			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", card, "TOPLEFT", 4, -y)
			y = y + ROW_H
			local here = open == row.id
			row.opened:SetShown(here)
			row.chev:SetText(here and "v" or ">")
			if row.sub then
				row.sub:SetShown(here)
				if here then
					row.sub:ClearAllPoints()
					row.sub:SetPoint("TOPLEFT", card, "TOPLEFT", 0, -y)
					y = y + row.sub:GetHeight()
				end
			end
		end
		card:SetHeight(y + 4)
		local anchor = card
		hbox:SetShown(open == "hidden")
		if open == "hidden" then
			hbox:ClearAllPoints()
			hbox:SetPoint("TOPLEFT", card, "BOTTOMLEFT", 0, -8)
			anchor = hbox
		end
		moreBtn:ClearAllPoints()
		moreBtn:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -10)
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
	local was = ns.FrameHider.onChange
	ns.FrameHider.onChange = function(o) if was then was(o) end if o == "teleport" then Values() end end
	ns.ShowMeListen(function()
		for _, eye in ipairs(eyes) do eye:Update() end
		if camera.Hover then camera.Hover() end
	end)
	content:HookScript("OnHide", function()
		for _, eye in ipairs(eyes) do if eye.running then ns.StopShowMe() break end end
		StopPlaying()
	end)
	stack:Continue(card, "label")

	ns.TeleportVisionPageTest = { -- (the tests' reads and clicks)
		Open = function(which) open = which Relayout() end,
		OpenMore = function(on) moreOpen = on and true or false Relayout() end,
		Control = function(key) return controls[key] end,
		Play = function() ns.ShowMe("teleport_picture", nil, true) end,
		State = function()
			return { open = open, more = moreCard:IsShown(), cine = cineRow:IsShown(), moreHeight = moreCard:GetHeight(),
				hider = hbox:IsShown(), height = card:GetHeight(),
				playing = playing ~= nil, loop = player:IsShown(), portal = portal.value:GetText(),
				camera = camera.value:GetText(), hidden = hidden.value:GetText(), drawn = fx:IsShown() }
		end }
	Relayout()
	canvas:SetScript("OnShow", kit.PageShown(Relayout, content))
	end
	ns.LazyPageBody(canvas, "Teleport Vision", MakeBody)
	canvas:Hide()
	kit.RegisterSubpage(canvas, "Teleport Vision")
end
end) -- (ns.Module "visions")
