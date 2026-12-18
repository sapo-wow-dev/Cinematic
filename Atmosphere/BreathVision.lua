-- Vitals Vision's low breath (its Breath tabs): under water, as your breath
-- runs out, dark water edges close in round the screen, the game's own
-- moving water art (screen effect 234, Hallowfall's Itchy Water, recoloured)
-- soaking in past them and a slow pulse in the last seconds; the game's
-- breath bar hidden meanwhile, if ticked. The user's own idea (2026-12-11,
-- Tools/features/requests.md).
-- Breath is the game's mirror timer "BREATH": MIRROR_TIMER_START gives its
-- value, max and rate (ms a ms, -1 draining, 10 filling as you come up),
-- _PAUSE and _STOP the rest; read plain on Forever (engine rule
-- forever.mirrortimer.breath-readable), so its share is worked out from the
-- last event, no call per frame. Nothing runs on land: the loop only while
-- the timer runs (or the page's test).
-- The Vision tab's Breath tab is its switch (on to start, with the page); the Style tab's
-- Breath tab its look. Both pages build their rows from here (LowHealth.lua's
-- panels call ns.BreathVisionRows and ns.BreathVisionStyleRows).

local _, ns = ...
-- (The Vision tab's Breath tab under the Vision's, and the Style tab's Breath
-- tab under it, whichever parts load, as Mana's. Data only.)
ns.VITALS_BREATH_TAB = "tabOn:VitalsVision:breath"
ns.SetPageMaster({ ns.VITALS_BREATH_TAB }, "lowHealth")
if ns.VITALS_TABS then
	ns.VITALS_TABS.breath = "tabOn:Vitals:breath"
	ns.SetPageMaster({ ns.VITALS_TABS.breath }, ns.VITALS_BREATH_TAB)
end
ns.Module("visions", function() -- (only with Visions loaded, Modules.lua)
local L = ns.L

local DEFAULTS = ns.DEFAULTS
local TAB = ns.VITALS_BREATH_TAB -- the Vision tab's Breath tab: low breath at all (on to start, the user's call 2026-12-11;
-- setups from before keep it off: Migrations.lua's BreathOffForOld)
DEFAULTS[TAB] = true
DEFAULTS.lowBreathAlways = true      -- its Show in row's Always (the rest: ROW_KEY's ticks and rule)
DEFAULTS.lowBreathStart = 0.7        -- breath (0-1) it starts creeping in below (a thin rim at first)
DEFAULTS.lowBreathFull = 0.1         -- ...and is all the way in at
DEFAULTS.lowBreathCalm = 1           -- strength out of a fight (drowning is as urgent out of one: 0.7 left it faint, qef97)
DEFAULTS.lowBreathHideBar = false    -- the game's breath bar stays (off from 2026-12-18; a player from before keeps on, Migrations.lua BreathBarKeepForOld)
DEFAULTS.lowBreathPulse = true       -- a slow pulse in the last seconds
DEFAULTS.lowBreathLook = "deep"      -- a LOOKS key
DEFAULTS.lowBreathStrength = 0.8     -- how strong the edges and water are at full
DEFAULTS.lowBreathEdges = true       -- dark edges closing in
DEFAULTS.lowBreathReach = 0.4        -- share of the screen the edges cover
DEFAULTS.lowBreathWater = true       -- the game's moving water art past the edges

local ROW_KEY = "vision:lowBreath"
local BREATH = "BREATH"
-- The looks: the edges' colour and the water art's (the user's pick: effect
-- 234 in blue, 2026-12-11, queue q99f8).
local LOOKS = {
	-- (Toned down after the first dive's shot, 2026-12-11, queue q5e92: at full
	-- the bright blue covered most of the screen and hid the dark edges.)
	-- (Then too faint, qef97: navy edges hardly showed against dark water.
	-- Edges near black now, the water between the two runs' blues.)
	deep = { edge = { 0, 0.01, 0.04 }, water = { 0.12, 0.34, 0.7 } },
	cold = { edge = { 0, 0.03, 0.05 }, water = { 0.16, 0.55, 0.66 } },
	murky = { edge = { 0.02, 0.03, 0.01 }, water = { 0.18, 0.34, 0.2 } },
}
local WATER_FX = 234      -- the game's screen effect drawn (ScreenEffects.lua; seen whole on Forever)
local EDGE_MOST = 1       -- the edges' darkness at Strength 100%
local WATER_MOST = 0.7    -- the water art's at Strength 100% (0.9 drowned out the edges, 0.45 hardly showed)
local WATER_WASH = 0.06   -- its flat colour wash (the effect's own 0.15 made the screen a solid blue)
local WATER_LAYERS = 0.5  -- its moving layers (the effect's own 0.6)
local WATER_OUT = 0.7     -- how far past the screen the water starts (only its corners show at first)
-- Its three stages (the user's ask, 2026-12-11: closer to drowning, more
-- apparent and urgent): a hint as it starts (a thin, faint rim), the edges
-- and water closing in down to Full, then the last stretch urgent.
local HINT_REACH = 0.3    -- the edges' reach as it starts, a share of Reach (all of it at Full)
local HINT_ALPHA = 0.5    -- ...and their darkness, a share of the full
local URGENT = 0.2        -- breath left (0-1) the urgent stretch starts at (about 12 s of 60)
local GASP_REACH = 0.4    -- how far the edges surge in on a beat at the end, a share of their reach
local GASP_FADE = 0.15    -- how much the water dims between beats
local DARK_MOST = 0.7     -- the whole screen's darkening at no breath left (blacking out)
local BEAT_SLOW, BEAT_FAST = 0.7, 2.4 -- beats a second as it starts and at no breath
local TEST_TIME, TEST_HOLD = 12, 2 -- the test: breath running out over this, then held
local TEST_MAX = 60000    -- the test's breath (ms): the game's 60 s
local CHECK_EVERY = 0.25  -- seconds between checks of where it shows (rules aren't cheap)

local db
local screen          -- the screen's drawer: { frame, edges, water }
local driver          -- runs it (its own frame: on with the UI hidden too)
local test            -- the page's test: { start } while it runs
local breath          -- the timer from its last event: { value, max, scale, paused, at }, nil when none
local barHidden       -- the game's bar we set to 0 (a pooled frame: put back at the stop)

local function Secret(value)
	return issecretvalue and issecretvalue(value)
end

-- The look's settings: the Style page's own while it's on and its Breath tab
-- is, else the defaults.
local function Look()
	local look = ns.StyleLook and ns.StyleLook("lowHealthStyle") or db
	if ns.VITALS_TABS and ns.VITALS_TABS.breath and not ns.PageOn(ns.VITALS_TABS.breath) then look = DEFAULTS end
	return look
end

-- 0 above Starts, 1 at Full and under, eased between.
local function Thresholds()
	local start = math.min(1, math.max(0.02, db.lowBreathStart or DEFAULTS.lowBreathStart))
	local full = math.max(0, math.min(start - 0.01, db.lowBreathFull or DEFAULTS.lowBreathFull))
	return start, full
end
local function Ease(t) return t * t * (3 - 2 * t) end
local function LevelAt(share)
	local start, full = Thresholds()
	if share >= start then return 0 end
	if share <= full then return 1 end
	return Ease((start - share) / (start - full))
end
ns.BreathVisionLevelAt = LevelAt -- (the offline check's)

-- Breath left now (ms) and its max, from the last event: the rate times the
-- time since, clamped (coming up it ran past max before the stop, Forever
-- 2026-12-11).
local function BreathLeft(now)
	local b = breath
	if not b then return nil end
	local left = b.value
	if not b.paused then left = left + b.scale * (now - b.at) * 1000 end
	return math.max(0, math.min(b.max, left)), b.max
end
ns.BreathVisionLeft = BreathLeft

-- The game's breath bar: retail's container (Forever too), else Classic
-- Era's three frames.
local function BreathBar()
	if MirrorTimerContainer and MirrorTimerContainer.GetActiveTimer then
		local ok, bar = pcall(MirrorTimerContainer.GetActiveTimer, MirrorTimerContainer, BREATH)
		return ok and bar or nil
	end
	for i = 1, 3 do
		local bar = _G["MirrorTimer" .. i]
		if bar and bar.timer == BREATH then return bar end
	end
end
local function PutBarBack()
	if barHidden then
		pcall(barHidden.SetAlpha, barHidden, 1)
		barHidden = nil
	end
end
local function HideBar()
	if barHidden then
		if barHidden:GetAlpha() ~= 0 then barHidden:SetAlpha(0) end -- (shown again by the game: hidden again)
		return
	end
	local bar = BreathBar()
	if bar and pcall(bar.SetAlpha, bar, 0) then barHidden = bar end
end

-- A drawer: a frame whose alpha is the level, the edges and water on it at
-- the look's full strength.
local function NewDrawer(parent)
	local d = { frame = CreateFrame("Frame", nil, parent) }
	d.frame:SetAllPoints(parent)
	if ns.NewScreenEffect and ns.ScreenEffectById then
		d.water = ns.NewScreenEffect(d.frame)
		d.water:Hide()
	end
	-- (The edges on a frame of their own over the water: on d.frame itself
	-- the water's frame drew over them and they hardly showed, q5e92.)
	local over = CreateFrame("Frame", nil, d.frame)
	over:SetAllPoints(d.frame)
	if d.water then over:SetFrameLevel(d.water.frame:GetFrameLevel() + 1) end
	-- (The blacking out: one black wash under the edges, the urgent stretch only.)
	d.dark = over:CreateTexture(nil, "BACKGROUND")
	d.dark:SetAllPoints(over)
	d.dark:SetColorTexture(0, 0, 0, 1)
	d.dark:Hide()
	d.edges = ns.CreateVignette(over)
	d.beat = 0
	return d
end

-- The look on a drawer (w, h: its size, a preview's; the screen's if nil).
-- calm: out of a fight (the strength out of combat).
local function Paint(d, calm, w, h)
	local look = Look()
	local colors = LOOKS[look.lowBreathLook] or LOOKS.deep
	local strength = (look.lowBreathStrength or DEFAULTS.lowBreathStrength)
		* (calm and (db.lowBreathCalm or DEFAULTS.lowBreathCalm) or 1)
	local edgeAlpha = look.lowBreathEdges and math.min(1, strength * EDGE_MOST) or 0
	local reach = look.lowBreathReach or DEFAULTS.lowBreathReach
	local water = look.lowBreathWater and true or false
	local screenW, screenH = ns.CoverSize()
	local width, height = w or screenW, h or screenH
	-- (Painted again only when something of it changed.)
	local p = d.painted
	if p and p.colors == colors and p.strength == strength and p.edgeAlpha == edgeAlpha and p.reach == reach
		and p.water == water and p.width == width and p.height == height then
		return
	end
	-- (The edges drawn each step as they close in: Edges, below.)
	d.edgeColor, d.reach, d.edgeKey = colors.edge, reach, nil
	d.waterOn = false
	if d.water then
		local fx = water and ns.ScreenEffectById(WATER_FX)
		-- (Set again only for a new colour: it sets every layer's file.)
		if fx and (not p or p.colors ~= colors or not d.waterSet) then
			d.waterSet = d.water:Set(fx, { color = colors.water, tint = WATER_WASH, alpha = WATER_LAYERS }) and true
				or false
		end
		d.waterOn = fx and d.waterSet or false
		if not d.waterOn then d.water:Hide() end
	end
	d.strength, d.edgeAlpha, d.width, d.height = strength, edgeAlpha, width, height
	p = p or {}
	p.colors, p.strength, p.edgeAlpha, p.reach, p.water, p.width, p.height =
		colors, strength, edgeAlpha, reach, water, width, height
	d.painted = p
end

-- The edges at a step: from a thin faint rim (level 0) to the full reach and
-- darkness (1), surging further in on a beat (gasp 0-1). Sized again only
-- when they've moved: 8 textures.
local function Edges(d, level, gasp)
	local reach = d.reach * (HINT_REACH + (1 - HINT_REACH) * level) * (1 + GASP_REACH * gasp)
	local alpha = d.edgeAlpha * (HINT_ALPHA + (1 - HINT_ALPHA) * level)
	local key = math.floor(reach * 500 + 0.5) * 1000 + math.floor(alpha * 500 + 0.5)
	if key == d.edgeKey then return end
	d.edgeKey, d.edgeReach = key, reach
	local e = d.edgeColor
	ns.SetVignette(d.edges, math.min(0.5, reach), alpha, e[1], e[2], e[3], d.width, d.height)
end

-- The water each frame: closing in from past the screen the lower you are,
-- moving, dimming between beats at the end.
local function Water(d, level, gasp, urgent, elapsed)
	if not d.waterOn then return end
	local grow = 1 + WATER_OUT * (1 - level)
	d.water:Place(d.width * grow, d.height * grow, 0)
	d.water:Step(elapsed)
	local fade = urgent > 0 and (1 - GASP_FADE * (1 - gasp)) or 1
	d.water:SetAlpha(math.min(1, d.strength * WATER_MOST * (0.5 + 0.5 * level) * fade))
	d.water:Show()
end

-- A drawer at a share of breath left (0-1): hidden above Starts, else the
-- edges and water closing in, and below URGENT (draining, its tick on) the
-- beats, faster toward the end, and the screen darkening. Returns whether
-- it shows, the level and the urgency.
local function Draw(d, share, draining, elapsed)
	local level = LevelAt(share)
	if level <= 0 then
		d.frame:Hide()
		d.dark:Hide()
		d.beat, d.urgent = 0, 0
		return false, 0, 0
	end
	local urgent = 0
	if draining and db.lowBreathPulse and share < URGENT then urgent = math.min(1, (URGENT - share) / URGENT) end
	local gasp = 0
	if urgent > 0 then
		d.beat = d.beat + elapsed * (BEAT_SLOW + (BEAT_FAST - BEAT_SLOW) * urgent)
		-- (A quick surge and a slower ease back: the peak early in each beat.)
		local t = d.beat % 1
		gasp = t < 0.25 and (t / 0.25) or (1 - (t - 0.25) / 0.75)
		gasp = gasp * gasp
		d.dark:SetAlpha(DARK_MOST * urgent * (d.strength or 1))
		d.dark:Show()
	else
		d.beat = 0
		d.dark:Hide()
	end
	d.urgent, d.gasp = urgent, gasp
	Edges(d, level, gasp * urgent)
	Water(d, level, gasp, urgent, elapsed)
	d.frame:SetAlpha(1)
	d.frame:Show()
	return true, level, urgent
end
-- (Vitals Vision page's preview, LowHealth.lua's ns.MakeVitalsVisionPreview:
-- its own drawer, painted and drawn by the same Paint and Draw.)
ns.BreathVisionParts = { New = NewDrawer, Paint = Paint, Draw = Draw, URGENT = URGENT }

local function Fighting()
	return InCombatLockdown() or ns.Flag(UnitAffectingCombat("player"))
end

local rowShows, rowReadAt = true, -1
local function RowShows(now)
	if db.lowBreathAlways then return true end
	if now - rowReadAt >= CHECK_EVERY then
		rowReadAt = now
		local ok, shows = pcall(ns.RowOnNow, ROW_KEY, false, true)
		rowShows = ok and shows and true or false
	end
	return rowShows
end

-- The test's breath: from just over Starts to nothing.
local function TestLeftAt(seconds)
	local start = Thresholds()
	return math.min(1, start + 0.05) * TEST_MAX * (1 - math.min(1, seconds / TEST_TIME))
end

-- What's wanted now: "test", "game" (the timer runs), or nil (hidden).
local function Wanted(now)
	if test then
		if now - test.start > TEST_TIME + TEST_HOLD then
			test = nil
		else
			return "test"
		end
	end
	if not breath or not ns.Setting(TAB) or ns.Flag(UnitIsDeadOrGhost("player")) or not RowShows(now) then
		return nil
	end
	return "game"
end

local shownMode
local calmAt, calmNow = -1, false
local function Update(elapsed)
	if not db or not screen then return end
	local now = GetTime()
	local mode = Wanted(now)
	if mode ~= "game" then PutBarBack() end
	if not mode then
		if shownMode then screen.frame:Hide() end
		shownMode, screen.level = nil, nil
		return
	end
	-- (Its fight check and look a few times a second, not each frame.)
	if now - calmAt >= CHECK_EVERY then
		calmAt, calmNow = now, not Fighting()
		Paint(screen, calmNow)
	end
	shownMode = mode
	local left, max
	if mode == "test" then
		left, max = TestLeftAt(now - test.start), TEST_MAX
	else
		left, max = BreathLeft(now)
		if db.lowBreathHideBar then HideBar() else PutBarBack() end
	end
	-- (Urgent only while it drains: coming up it refills.)
	local draining = mode == "test" or breath and breath.scale < 0
	local _, level = Draw(screen, max and max > 0 and left / max or 1, draining, elapsed or 0)
	screen.level = level
end

-- Settings changed (the pages): painted again, checked again.
function ns.RefreshBreathVision()
	if not screen then return end
	rowReadAt, calmAt = -1, -1
	screen.painted = nil
	Update(0)
	if driver then ns.WakeFeatureLoop(driver) end
end

-- The page's test: your breath running out over 10 seconds on the screen,
-- whatever the switches say.
function ns.TestBreathVision()
	if not screen then return end
	test = { start = GetTime() }
	ns.RefreshBreathVision()
end
function ns.StopBreathVisionTest()
	test = nil
	ns.RefreshBreathVision()
end
function ns.BreathVisionTestLeft()
	if not test then return nil end
	return math.max(0, test.start + TEST_TIME + TEST_HOLD - GetTime())
end

-- (The test's and /cine debug's: what it's doing now.)
function ns.BreathVisionState()
	if not screen then return { ready = false } end
	local left, max = BreathLeft(GetTime())
	return {
		ready = true, mode = shownMode, shown = screen.frame:IsShown(), alpha = screen.frame:GetAlpha(),
		level = screen.level, strength = screen.strength, edgeAlpha = screen.edgeAlpha,
		edgeReach = screen.edgeReach, urgent = screen.urgent or 0, gasp = screen.gasp or 0,
		dark = screen.dark:IsShown() and screen.dark:GetAlpha() or 0,
		water = screen.waterOn and screen.water.frame:IsShown() or false, waterSet = screen.waterOn and true or false,
		on = ns.Setting(TAB) and true or false, timer = breath ~= nil, left = left, max = max,
		scale = breath and breath.scale, paused = breath and breath.paused,
		barHidden = barHidden ~= nil, bar = BreathBar(), frame = screen.frame,
	}
end

-- A timer's numbers, kept if plain (untested in a fight: a secret one is
-- left out, nothing shown).
local function Keep(value, max, scale, paused)
	if Secret(value) or Secret(max) or Secret(scale) or type(value) ~= "number" or type(max) ~= "number"
		or max <= 0 then
		breath = nil
		return
	end
	-- (A secret paused flag: never compared (that errors), taken as running. Card
	-- Tools/audits/2026-12-11-breath-secret-read.md.)
	breath = { value = value, max = max, scale = tonumber(scale) or -1,
		paused = not Secret(paused) and paused and paused ~= 0 or false, at = GetTime() }
end

-- One already running (a /reload under water): read from the game.
local function ReadRunning()
	if not GetMirrorTimerInfo then return end
	for i = 1, 3 do
		local name, _, max, scale, paused = GetMirrorTimerInfo(i)
		-- (A secret name: never compared (that errors), taken as breath, as the
		-- events take it below. Checkup 2026-12-11.)
		if Secret(name) or name == BREATH then
			local value = GetMirrorTimerProgress and GetMirrorTimerProgress(BREATH)
			Keep(value, max, scale, paused)
			return
		end
	end
	breath = nil
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", ns.Profiled("Breath Vision events", function(_, event, name, value, max, scale, paused)
	if event == "PLAYER_LOGIN" then
		db = ns.GetDB()
		local holder = CreateFrame("Frame", nil, UIParent)
		ns.CoverWorld(holder)
		holder:SetFrameStrata("BACKGROUND")
		holder:SetFrameLevel(2) -- (with Mana's: over the health edges, under the letterbox)
		holder:EnableMouse(false)
		ns.AddOverlay(holder) -- (shown with the UI hidden too)
		screen = NewDrawer(holder)
		screen.frame:Hide()
		driver = CreateFrame("Frame")
		-- (Its loop turned off for failing: put away, the bar put back.)
		local function Clear()
			test, shownMode = nil, nil
			screen.painted, screen.level = nil, nil
			screen.frame:Hide()
			PutBarBack()
		end
		-- (Every frame, only while the timer runs with its tab on, or a test,
		-- or still shown: the water moves. Nothing on land.)
		ns.FeatureLoop(driver, ns.Profiled("Breath Vision", function(_, elapsed)
			Update(elapsed)
		end), function()
			if test or shownMode or barHidden then return true end
			return breath ~= nil and ns.Setting(TAB) and true or false
		end, nil, Clear)
		for _, other in ipairs({ "MIRROR_TIMER_START", "MIRROR_TIMER_STOP", "MIRROR_TIMER_PAUSE",
			"PLAYER_ENTERING_WORLD", "PLAYER_DEAD" }) do
			events:RegisterEvent(other)
		end
		return
	elseif event == "PLAYER_ENTERING_WORLD" then
		ReadRunning()
	elseif event == "PLAYER_DEAD" then
		breath = nil
		PutBarBack()
	elseif not Secret(name) and name ~= BREATH then
		return -- (fatigue, feign death: not ours; a secret name, never compared (that errors), taken as breath)
	elseif event == "MIRROR_TIMER_START" then
		Keep(value, max, scale, paused)
	elseif event == "MIRROR_TIMER_PAUSE" then
		-- (Its args: the name and paused. Folded in where it stands now.)
		if breath then
			breath.value = BreathLeft(GetTime())
			-- (A secret paused flag can't be read: the state it had stays.)
			if not Secret(value) then breath.paused = value and value ~= 0 or false end
			breath.at = GetTime()
		end
	elseif event == "MIRROR_TIMER_STOP" then
		breath = nil
		PutBarBack()
	end
	Update(0)
	if driver then ns.WakeFeatureLoop(driver) end
end))

-- The Vision tab's Breath tab: where it shows, from how low, and a test.
-- (LowHealth.lua's CreateVitalsVisionPanel, inside the tab's section.)
-- (preview: the page's, ns.MakeVitalsVisionPreview's: its rows watched on the Breath tab.)
function ns.BreathVisionRows(kit, content, stack, Changed, preview)
	local function Apply()
		Changed()
		ns.RefreshBreathVision()
	end
	local header = stack:Header(content, L["Show in"])
	local lastRow = ns.ShowTable(content, header, {
		opts = { anyFight = true }, underHeader = true,
		{ key = ROW_KEY, label = L["Low breath"], alwaysKey = "lowBreathAlways",
			alwaysOn = function() return ns.GetDB().lowBreathAlways end,
			setAlways = function(value) ns.GetDB().lowBreathAlways = value Apply() end,
			alwaysTip = L["Shows everywhere, so the other columns don't change anything."],
			apply = Apply },
	}, L["Low breath"])
	stack:Continue(lastRow, "label")

	stack:Header(content, L["Low breath"])
	local line = stack:Add(kit.BoxLine(content), "label")
	line:Box(L["Starts"], "lowBreathStart", 10, 100, 5, "%d%%", 100,
		L["The edges start closing in when your breath drops below this."], Apply)
	line:Box(L["Full"], "lowBreathFull", 0, 90, 5, "%d%%", 100,
		L["The edges are all the way in when your breath drops to this. Keep it below Starts."], Apply)
	local calm = stack:Add(kit.BoxLine(content), "label")
	calm:Box(L["Strength out of combat"], "lowBreathCalm", 0, 100, 5, "%d%%", 100,
		L["How strong it is out of a fight."], Apply)
	for _, tick in ipairs({
		{ "lowBreathHideBar", L["Hide the game's breath bar"], L["The game's breath bar is hidden while you're under water."] },
		{ "lowBreathPulse", L["Pulse near the end"], L["In your last seconds of breath, the edges surge in on a quickening beat and the screen darkens."] },
	}) do
		local key = tick[1]
		local check = stack:Add(kit.Check(content, key, tick[2], tick[3], function(value)
			ns.GetDB()[key] = value
			Apply()
			kit.Refresh()
		end), "check")
		if preview then preview:Watch(check, key == "lowBreathPulse" and "bpulse" or "bbar", "breath") end
	end
	if preview then
		preview:Watch(line, "bstart", "breath")
		preview:Watch(calm, "bcalm", "breath")
	end

	-- Test: on the screen, your breath running out; Stop with the seconds
	-- left meanwhile.
	local holder = CreateFrame("Frame", nil, content)
	holder:SetSize(420, 26)
	local button = ns.PanelButton(holder)
	button:SetSize(90, 22)
	button:SetPoint("LEFT", 2, 0)
	button:SetText(L["Test"])
	kit.Tooltip(button, L["Shows your breath running out on the screen."])
	button:SetScript("OnClick", function()
		if ns.BreathVisionTestLeft() then ns.StopBreathVisionTest() else ns.TestBreathVision() end
	end)
	local wait = 0
	ns.SetOnUpdate(button, function(self, elapsed)
		wait = wait - elapsed
		if wait > 0 then return end
		wait = 0.2
		local left = ns.BreathVisionTestLeft()
		self:SetText(left and L["Stop (%d)"]:format(math.ceil(left)) or L["Test"])
	end)
	button.pageSwitch = false -- (works with the switches off too)
	stack:Add(holder, "label")
	ns.breathVisionTestButton = button
	return button
end

-- The Style tab's Breath tab: the look, and a preview of it closing in.
-- rows: the page's ns.StyleRows. (LowHealth.lua's CreateVitalsStylePanel.)
function ns.BreathVisionStyleRows(kit, content, stack, rows)
	rows.Choices(L["Look:"], "lowBreathLook", {
		{ "deep", L["Deep"], L["Deep blue water."] },
		{ "cold", L["Cold"], L["Cold, bright cyan water."] },
		{ "murky", L["Murky"], L["Dark, green-brown water."] },
	})
	rows.Boxes():Box(L["Strength"], "lowBreathStrength", 10, 100, 5, "%d", 100,
		L["How strong the edges and the water are when your breath is out."], nil, "%")
	local edges = rows.Check("lowBreathEdges", L["Dark edges"], L["Dark edges close in as your breath runs out."])
	rows.Boxes(edges):Box(L["Reach"], "lowBreathReach", 10, 50, 1, "%d", 100,
		L["How far in from the screen's edges they come."],
		function(d) return rows.On(d) and d.lowBreathEdges end, "%")
	rows.Check("lowBreathWater", L["Moving water"], L["The game's own water art moves in from past the edges."])

	-- The preview: the page's backdrop, the look drawn on it at a low breath
	-- (or the test's).
	local W = 400
	local preview = CreateFrame("Frame", nil, content)
	preview:SetSize(W, 225)
	if preview.SetClipsChildren then preview:SetClipsChildren(true) end
	local stage = CreateFrame("Frame", nil, preview)
	stage:SetAllPoints()
	stage:SetFrameLevel(preview:GetFrameLevel() + 2)
	local caption = kit.Label(preview, "GameFontDisableSmall", L["Preview"])
	caption:SetPoint("TOPLEFT", 6, -5)
	caption.searchSkip = true
	local breathText = kit.Label(preview, "GameFontHighlightSmall", "")
	breathText:SetPoint("TOPRIGHT", -82, -9)
	breathText.searchSkip = true
	local d = NewDrawer(stage)
	local sim
	function preview:Refresh()
		if not self:IsVisible() then return end
		local width, height = ns.CoverSize()
		self:SetHeight(math.floor(W * height / math.max(width, 1) + 0.5))
		ns.StyleScene(self)
	end
	local paintWait = 0
	ns.SetOnUpdate(preview, function(self, elapsed)
		if not db then return end
		paintWait = paintWait - elapsed
		if paintWait <= 0 then
			paintWait = CHECK_EVERY
			Paint(d, false, self:GetWidth(), self:GetHeight())
		end
		-- (At rest: closing in, a third of your breath left; the test: all
		-- three stages.)
		local left = TEST_MAX * 0.3
		if sim then
			local t = GetTime() - sim
			if t > TEST_TIME + TEST_HOLD then sim = nil else left = TestLeftAt(t) end
		end
		Draw(d, left / TEST_MAX, true, elapsed)
		breathText:SetText(("%s %d%%"):format(L["Breath"], math.floor(left / TEST_MAX * 100 + 0.5)))
	end)
	preview.pageSwitch = false
	stack:Add(preview, "label")
	kit.AddControl(preview)
	local testButton = ns.StylePreviewTest(preview, kit, L["Shows your breath running out in the preview and on screen."],
		function()
			if ns.BreathVisionTestLeft() then
				sim = nil
				ns.StopBreathVisionTest()
			else
				sim = GetTime()
				ns.TestBreathVision()
			end
		end)
	local wait = 0
	ns.SetOnUpdate(testButton, function(self, elapsed)
		wait = wait - elapsed
		if wait > 0 then return end
		wait = 0.2
		local left = ns.BreathVisionTestLeft()
		self:SetText(left and L["Stop (%d)"]:format(math.ceil(left)) or L["Test"])
	end)
	ns.breathVisionPreview = preview
	return preview
end
end) -- (ns.Module "visions")
