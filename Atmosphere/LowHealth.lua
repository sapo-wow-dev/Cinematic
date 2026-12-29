-- Vitals Vision, low-health edges: as your health drops, dark edges creep in round the
-- screen, like the death screen's vignette, with a theme's art soaking in
-- past them (blood, smoke, a glow: Media/make_lowhealth.py), the world's
-- colour draining if ticked, a heartbeat that quickens as you weaken and a
-- flash on big hits. So you can tell how you're doing without the portrait. Themes are in
-- LowHealthThemes.lua: one for each class's talent trees, picked by Auto.
-- Its own overlay, under the UI like the death screen's; the death screen
-- takes over as you die. This is Vitals Vision: its page is at the bottom.

local ADDON_NAME, ns = ...
local CreateFrame, hooksecurefunc, C_Timer = ns.TimedFile("Atmosphere/LowHealth.lua")
-- (Its tabs' switches, each under the Vision's (the Style tab's and the
-- Vision page's Health), whichever parts load: the switch tree's shape the
-- same. Data only. Audit 2026-11-25)
ns.VITALS_TABS = { general = "tabOn:Vitals:general", blizzard = "tabOn:Vitals:blizzard",
	cinematic = "tabOn:Vitals:cinematic", swirl = "tabOn:Vitals:swirl", effect = "tabOn:Vitals:effect",
	mana = "tabOn:Vitals:mana" } -- (Mana: low mana's look, ManaVision.lua; under the Vision page's Mana)
ns.VITALS_HEALTH_TAB = "tabOn:VitalsVision:health"
for _, key in pairs(ns.VITALS_TABS) do ns.SetPageMaster({ key }, "lowHealth") end
ns.SetPageMaster({ ns.VITALS_HEALTH_TAB }, "lowHealth")
ns.SetPageMaster({ "lowHealthEdges", "lowHealthStart", "lowHealthFull", "lowHealthRamp", "lowHealthCalm",
	"lowHealthFollow", "lowHealthLiftSpeed", "lowHealthFollowGame", "lowHealthFlashHit", "lowHealthFlashAdded" },
	ns.VITALS_HEALTH_TAB)
ns.Module("visions", function() -- (the rest of this file: only with Visions loaded, Modules.lua)
local L = ns.L

local DEFAULTS = ns.DEFAULTS
DEFAULTS.lowHealth = false         -- Vitals Vision at all (its page's switch)
DEFAULTS.lowHealthEdges = true     -- the screen's edges closing in (the health bars are below)
DEFAULTS.lowHealthAlways = true    -- ...everywhere: its Show in row's Always (the rest: ROW_KEY's ticks and rule)
DEFAULTS.lowHealthFollowGame = true -- no edges while the game's "Do Not Flash Screen at Low Health" is ticked
DEFAULTS.lowHealthTheme = "auto"   -- a theme's key (LowHealthThemes.lua), or by class and talents
DEFAULTS.lowHealthStart = 0.75     -- health (0-1) they start creeping in below
DEFAULTS.lowHealthFull = 0.15      -- ...and are all the way in at
DEFAULTS.lowHealthRamp = 0.5       -- 0: evenly between them; up to 1: little at first, most near Full
DEFAULTS.lowHealthSound = "auto"   -- played on reaching that: your class and spec's, "off", or a file number
DEFAULTS.lowHealthSoundVolume = 1  -- ...at this share of your ambient volume (over 1: louder; under 1 plays as 1)
DEFAULTS.lowHealthReach = 0.3      -- share of the screen's height the top and bottom shadow covers at full
DEFAULTS.lowHealthReachSides = 0.3 -- ...and of its width, the sides' (each reach has a Sides, the same way)
DEFAULTS.lowHealthDark = 0.85      -- the shadow's darkness at full
DEFAULTS.lowHealthRed = 0.6        -- 0 black (like the death screen) to 1 the theme's colour
DEFAULTS.lowHealthBloodAlpha = 0.9
DEFAULTS.lowHealthBloodReach = 0.7 -- how far in our art comes at full (0-1), top and bottom
DEFAULTS.lowHealthBloodReachSides = 0.7
-- Blizzard art: the game's screen effects, a layer of their own over ours
-- (LowHealthThemes.lua's patterns). "auto": the theme's pick, and the pattern's
-- own mask and colors.
DEFAULTS.lowHealthGamePattern = "auto" -- or a pattern's file number
DEFAULTS.lowHealthGameMask = "auto"    -- or "none", or a mask's file number
DEFAULTS.lowHealthGameColors = "auto"  -- or "theme" (greyed, tinted) or "own"
DEFAULTS.lowHealthGamePattern2 = "auto" -- a second pattern over the first: the theme's pick, "none" or a file number
DEFAULTS.lowHealthGameDrift = true      -- the patterns drift slowly (not an edge, like the red one)
DEFAULTS.lowHealthGameAlpha = 0.6
DEFAULTS.lowHealthGameReach = 0.7  -- how far in Blizzard art comes at full (0-1), top and bottom
DEFAULTS.lowHealthGameReachSides = 0.7
-- Our effects (with the shadow, heartbeat, grade and flash below).
DEFAULTS.lowHealthSparks = true    -- the theme's sparks and haze
DEFAULTS.lowHealthSwirlAlpha = 0.25 -- the theme's swirl (its opacity, times each layer's; 0: none)
DEFAULTS.lowHealthHeat = true      -- the theme's rising heat (fire themes)
DEFAULTS.lowHealthPortalAlpha = 0.8 -- the theme's portal (dev copy for now; 0: none)
DEFAULTS.lowHealthRipple = true    -- a wave of the game's art creeping in on each beat
DEFAULTS.lowHealthStrength = 0.5   -- the look's strength: half as set, scaled down to none or up to double
DEFAULTS.lowHealthReachAll = 0.5   -- every reach (shadow, both arts): half as set, down to none or up to double
DEFAULTS.lowHealthBrightness = 0.5 -- both arts' colors: half as set, down toward black or up toward white
DEFAULTS.lowHealthStyle = true     -- the Style hub's page: its look as set there (off: the defaults')
DEFAULTS.lowHealthPulse = true     -- a heartbeat: the edges throb
DEFAULTS.lowHealthPulseAmount = 0.25
DEFAULTS.lowHealthBpmSlow = 60     -- beats a minute as they start creeping in...
DEFAULTS.lowHealthBpmFast = 140    -- ...and at full
DEFAULTS.lowHealthFollow = 0.1     -- seconds to close all the way in after a drop (quick: it's a warning)
DEFAULTS.lowHealthLiftSpeed = 0.4  -- the most it lifts a second after healing (share of all the way);
                                   -- it eases up to that speed and slows as it settles
DEFAULTS.lowHealthFlash = true     -- a flash at the edges on a big hit
DEFAULTS.lowHealthFlashDark = 0.35 -- how much darker the shadow gets in a flash
DEFAULTS.lowHealthFlashTint = 0.6  -- how far a flash turns the shadow to the theme's flash colour
DEFAULTS.lowHealthFlashTime = 0.6  -- seconds a hit's flash takes to fade
DEFAULTS.lowHealthFlashHit = 0.08  -- share of your health lost at once that counts
DEFAULTS.lowHealthFlashAdded = 0.2 -- ...or lost in smaller hits adding up (since the last, in a fight)
DEFAULTS.lowHealthCalm = 0.6       -- strength out of combat (eating up, say)
-- The page's test: health falling from one share to another over some seconds.
DEFAULTS.lowHealthTestFrom = 1
DEFAULTS.lowHealthTestTo = 0.1
DEFAULTS.lowHealthTestTime = 8
DEFAULTS.lowHealthTestHits = true  -- falls in hits (flashing) rather than smoothly

local db
local ROW_KEY = "vision:lowHealth"
local EDGE_START = 0.05      -- share of the screen the shadow covers as it starts in
-- (The art is the outer tenth or so of its texture, so a little over a
-- screen already puts it past the edges: much more and it only shows at full.)
local ART_OUT = 1.35         -- the art's size (screens) as it starts: about all past the edges
local ART_DEEPEST = 1        -- ...and at full with Reach 100% (no smaller: it must cover the screen)
local ART_SHALLOWEST = 1.2   -- ...and at full with Reach 0%
local DEATH_FADE = 0.5       -- seconds to clear as you die (the death screen takes over)
local LIFT_EASE = 0.8        -- how quickly the lift speeds up and slows down (a second, each second)
local TEST_HOLD = 2          -- seconds the test stays at its last share before handing back
local TEST_HIT_EVERY = 0.7   -- seconds between the test's hits
local ART = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Textures\\LowHealth\\"
-- Game art (the Game art themes, LowHealthThemes.lua, or over any theme with
-- /cine debug gameart): the game's own low-health edge in place of our art,
-- greyed and tinted by the theme, and a wave of it creeping in on each beat.
local GAME_EDGE = "Interface\\FullScreenTextures\\LowHealth"
local RIPPLE_SPAN = 0.25           -- how far past the art each wave starts (screens)
local RIPPLE_ALPHA = 0.7
local WHITE = { 1, 1, 1 }           -- (Blizzard art in its own colors: untinted)
local SWAY = 0.012                 -- how far a sloshing theme's art rocks (share of the height, times its sway)
local DRIFT = { 0.012, -0.008 }    -- Blizzard art's drift (tiles a second, across and down) unless its pattern says
local SECOND_ALPHA = 0.6           -- the second pattern's opacity, next to the first's
-- Sparks (a theme's sparks, LowHealthThemes.lua): the few sprites left, each
-- its own texture: lightning flickering in by the top edge, stars twinkling,
-- motes rising, gas billowing in.
local MAX_SPARKS = 24
local FADE_IN, FADE_END = 0.3, 1.2 -- seconds those that fade fade in and out over
local GAS_REACH = 0.2              -- gas starts this share of the shadow's reach in (by the edge)...
local GAS_DRIFT = 0.03             -- ...and billows this share of the way to the middle
local SPIRAL_TURN = 0.45           -- a spiraling spark's turn round the middle over its life (turns)...
local SPIRAL_IN = 0.65             -- ...and the share of the way to the middle it comes
local ORBIT_SPEED = 0.35           -- an orbiting spark's speed round the middle (radians a second)
-- Swirls (a theme's swirl, LowHealthThemes.lua): up to two layers, each a
-- texture over the whole screen, turning, clear in its middle; the bigger it
-- is, the further out its clear middle reaches, so it closes in as it shrinks.
local MAX_SWIRLS = 2
-- Rising heat (a theme's heat, LowHealthThemes.lua): soft wisps scrolling up
-- from the bottom edge, flickering, in two layers at their own speeds; they
-- rise higher the weaker you are.
local HEAT_LAYERS = { { tiles = 4, speed = 0.12, alpha = 1 }, { tiles = 7, speed = 0.2, alpha = 0.6 } }
local HEAT_LOW, HEAT_HIGH = 0.12, 0.55 -- how far up the screen it shows as it starts, and at full (times its reach)
local SWIRL_FRONT = 0.36   -- where a swirl texture is half there (a share of its half-width)
local SWIRL_OUT = 1.15     -- its front as it starts (shares of the way from the middle to a corner)...
local SWIRL_DEEPEST = 0.37 -- ...and at full with reach 100% (no further: it must still cover the corners)
-- The portal (a theme's portal; the dev copy's only for now): one of the
-- game's portal models facing the camera, so near its rim is past the
-- screen's edges, further away the weaker you are, so its swirling rim closes
-- in. Distances in the model frame's own units (tested, retail: at -10 the
-- old dungeon portal's rim frames the screen, the middle clear; at 0 it's all
-- round the camera, unseen).
-- A game effect (a theme's effect: one of the game's own full-screen effects,
-- ScreenEffects.lua): its area this much bigger than the screen as it starts
-- (its edges past the screen's), the screen's size at full, so it closes in.
local EFFECT_OUT = 0.35
-- (Its reach (the theme's effect.reach, 0-1, half: as the game has it):
-- above half, its shape drawn up to this share of the way to the middle
-- at full (pulled further, past the shape's edge the effect fills in as a
-- flat band); below, pushed out past the screen by up to as much, all
-- along, so less of it shows.)
local EFFECT_REACH_MOST = 0.33
local PORTAL_OUT = -4      -- as it starts
local PORTAL_FULL = -10    -- at full, unless the theme's portal says

-- The colour grade: a layer over the whole screen that multiplies what's
-- under it (the world, not the UI above), so it can't grey colours out, only
-- darken and tint them: toward this grey, tinged GRADE_TINT of the way to the
-- theme's flash colour. White is no change, so it fades by its colour.
local GRADE_GREY = { 0.6, 0.63, 0.68 }
local GRADE_TINT = 0.3

local frame, driver -- (the screen's overlay, and what runs it)
-- What draws the edges: the screen's, and the Style page's preview's, each
-- (NewDrawer) { frame, its textures: body, glow, ripple (game art only),
-- theirs and theirsWave (Blizzard art's layer and its wave), edges (the
-- shadow), grade, sparks; shown (the theme they're set up for), pick
-- (Blizzard art's: { pattern, mask, tiles, own, paint }, or nil), gameArt (the
-- game's art in place of ours), reach (the shadow's as last shown: sparks
-- start about there), artScale (the art's size now), level, flash, beat }.
local screen
-- (/cine debug gameart's, over any theme: true; or the dev page's tester's
-- layers: { pattern = file number, mask = one or nil, center = the middle's
-- hole's size or nil, tiles = across the art, paint = drawn as paint }. The
-- screen's only.)
local gameArtTest
local theme -- (the theme wanted)
local demoTheme -- (/cine vital demo's theme now, over the one picked)
local autoTheme, autoGameTheme -- (Auto's picks, ours and Game art's, until your talents change)
local level, flash = 0, 0 -- the screen's: shown (0-1), the hit flash (0-1)
local liftSpeed = 0 -- (lifting now: a share of all the way a second)
local lastHealth -- (share, for spotting big hits)
local test -- the page's test running: { from, to, time, start, hits }
local glimpse -- (the welcome window's quick look shown: true till the edges settle, after its test too)
local secretCurves = {} -- (health that's secret: its alpha from the game, by these curves; by setting prefix)
-- (Health secret, so Update can't see hits: the hit event's, since the last
-- frame. Lost: a share of your health.)
local woundLost, woundHit = 0, false
local healthGuess -- (your health while it's secret: the last plain share, less hits, plus heals)
local lostAdding = 0 -- (lost since the last flash, for Hits adding up to; again each fight)
local shadowColor = { 0, 0, 0 }

-- The look's settings (the Style hub's Vitals Vision page): its own while
-- that page is on, else the defaults.
local function Look()
	return ns.StyleLook and ns.StyleLook("lowHealthStyle") or db
end

-- The look for a theme. A theme's own defaults (its look, LowHealthThemes.lua)
-- are the page's settings while it's shown (SyncThemeLook), so the page shows
-- what's used; with the page off, they're over the defaults here. (One proxy
-- for each theme and look, made once.)
-- Strength (lowHealthStrength, 0-1) scales these: at half, each as set; down
-- to none at 0, up to double at full, up to its most ({ most, share it
-- scales by }: reach only partly, so it never shrinks to nothing).
local SCALED = {
	lowHealthDark = { 1, 1 }, lowHealthPulseAmount = { 0.6, 1 }, lowHealthBloodAlpha = { 1, 1 },
	lowHealthGameAlpha = { 1, 1 }, lowHealthReach = { 0.5, 0.5 }, lowHealthReachSides = { 0.5, 0.5 },
	lowHealthSwirlAlpha = { 1, 1 }, lowHealthPortalAlpha = { 1, 1 },
}
-- (Reach, the master one (lowHealthReachAll), scales every reach the same way.)
local REACHES = { lowHealthReach = { 0.5, 0.5 }, lowHealthBloodReach = { 1, 1 }, lowHealthGameReach = { 1, 1 },
	lowHealthReachSides = { 0.5, 0.5 }, lowHealthBloodReachSides = { 1, 1 }, lowHealthGameReachSides = { 1, 1 } }
local function Scaled(value, by, scaled)
	return math.min(scaled[1], value * (1 + (by * 2 - 1) * scaled[2]))
end
-- (Settings a theme never sets, the player's alone: none now; the color grade,
-- once one, follows Strength.)
local NOT_THEMES = {}
local themed = {}
-- Its tabs, each a container (2026-11-17, the user's rule): off, its layer
-- is off (its opacity 0, its ticks off), under the Vision's switch (not the
-- Style page's: that one off is the theme as written, not no effect).
-- (On ns: this file's main chunk is near Lua's 200 locals.)
-- (ns.VITALS_TABS and their masters: above ns.Module. Audit 2026-11-25)
for _, key in pairs(ns.VITALS_TABS) do
	DEFAULTS[key] = true
end
-- The Vision page's switches (tabs from 2026-11-23, rows since 2026-12-24): Health, the edges here, and Mana
-- (ManaVision.lua's, off to start). Health off: no edges.
DEFAULTS[ns.VITALS_HEALTH_TAB] = true
ns.VITALS_TAB_OFF = { lowHealthGameAlpha = "blizzard", lowHealthBloodAlpha = "cinematic", lowHealthPortalAlpha = "cinematic",
	lowHealthSparks = "cinematic", lowHealthSwirlAlpha = "swirl", lowHealthDark = "general", lowHealthPulse = "general" }
-- (Its values kept on the proxy itself, read straight off it, for HOLD seconds: each read walked two proxies
-- and the switches over the setting, ~1,280 a second in a fight, 30% of our own work there
-- (Tools/perf/ledger.md, 2026-12-28). Let go at once by a settings bump, another profile, CineMode on or off,
-- a theme put on (SyncThemeLook) and RefreshLowHealth; none kept while our settings window or Style Studio is
-- open. No garbage. ns.perfOld.vitalsLook: read afresh each time, as before.)
ns.vitalsLook = { HOLD = 0.25, at = -1, keep = false }
function ns.vitalsLook.Drop()
	ns.vitalsLook.at = -1
	for _, byBase in pairs(themed) do
		for _, proxy in pairs(byBase) do wipe(proxy) end
	end
end
function ns.vitalsLook.Fresh()
	local kept, now = ns.vitalsLook, GetTime()
	local keep = not (ns.perfOld and ns.perfOld.vitalsLook)
		and not (ns.SettingsWindowOpen and ns.SettingsWindowOpen())
	if keep and kept.keep and now >= kept.at and now - kept.at < kept.HOLD and kept.stamp == ns.settingsStamp
		and kept.cine == ns.lastCinematic and kept.db == ns.db then return end
	if kept.keep or keep then kept.Drop() end
	kept.keep, kept.at, kept.stamp, kept.cine, kept.db = keep, now, ns.settingsStamp, ns.lastCinematic, ns.db
end
local function ThemeLook(base, wanted)
	ns.vitalsLook.Fresh()
	wanted = wanted or false
	local byBase = themed[wanted] or {}
	themed[wanted] = byBase
	local proxy = byBase[base]
	if not proxy then
		local function Read(key)
			local tab = ns.VITALS_TAB_OFF[key]
			if tab and not ns.PageOn(ns.VITALS_TABS[tab]) then
				local was = base[key]
				return type(was) == "number" and 0 or (type(was) == "boolean" and false) or was
			end
			local value = base[key]
			local own = wanted and wanted.look and not NOT_THEMES[key] and wanted.look[key]
			if own ~= nil and not (ns.StyleOn and ns.StyleOn("lowHealthStyle")) then value = own end
			local scaled = SCALED[key]
			if scaled and type(value) == "number" then
				value = Scaled(value, base.lowHealthStrength or 0.5, scaled)
			end
			local reach = REACHES[key]
			if reach and type(value) == "number" then
				value = Scaled(value, base.lowHealthReachAll or 0.5, reach)
			end
			return value
		end
		proxy = setmetatable({}, { __index = function(self, key)
			local value = Read(key)
			if ns.vitalsLook.keep then rawset(self, key, value) end
			return value
		end })
		byBase[base] = proxy
	end
	return proxy
end

-- A theme's own defaults onto the page's settings as it's shown, so the
-- page's controls show what's used: each still at its default (or as the
-- last theme set it) takes the theme's; one the player changed stays theirs.
-- (lowHealthFromTheme: the theme last put on, and what it set.)
local function SyncThemeLook(wanted, again, reset)
	if not (db and wanted) then return end
	local from = db.lowHealthFromTheme
	if not from then
		from = {}
		db.lowHealthFromTheme = from
	end
	-- (The themes redrawn since it was put on: the new defaults for the old,
	-- once; a setting the player had put back at the plain default stays there.)
	local redrawn = from.theme and from.v ~= ns.LOW_HEALTH_VERSION
	if from.theme == wanted.key and not again and not redrawn then return end
	local theirs = redrawn and not reset and {}
	for key, value in pairs(from.values or {}) do
		if db[key] == value then
			db[key] = DEFAULTS[key] -- (untouched: back)
		elseif theirs then
			theirs[key] = true
		end
	end
	from.v = ns.LOW_HEALTH_VERSION
	local values = {}
	for key, value in pairs(wanted.look or {}) do
		if not NOT_THEMES[key] and db[key] == DEFAULTS[key] and not (theirs and theirs[key]) then
			db[key] = value
			values[key] = value
		elseif db[key] == value then
			values[key] = value -- (already the theme's: still the theme's, not theirs)
		end
	end
	from.theme, from.values = wanted.key, values
	ns.vitalsLook.Drop() -- (the settings just written: this frame's look reads them)
end

-- Players' own themes and their versions of ours (the Style page's theme
-- controls), in the profile: db.lowHealthThemeEdits (ours: key -> the
-- theme's fields as they've set them, all of them) and db.lowHealthMyThemes
-- ("my<n>" -> a theme of theirs: name, from (the theme it started as, for
-- its look and Blizzard art) and its fields). Built over LowHealthThemes.lua's
-- into ns.LOW_HEALTH_THEME(S) when they change, or a profile brings others.
local THEME_FIELDS = { "edge", "body", "glow", "glowAlpha", "shadow", "flash", "pulse", "bpm", "sparks", "swirl",
	"effect" }
-- (The edges offered, by the name shown for each: the soft ones, no drawn
-- shapes. OLD_EDGES: from before the redraw (2026-12-24) and an old theme's
-- Frost, drawn for a player's theme that has one, so it looks as they made it.)
local EDGES = { { "Shroud", "Smoke" }, { "Halo", "Glow" }, { "Seep", "Soak" }, { "Hoar", "Rime" }, { "Pelt", "Fur" } }
local OLD_EDGES = { Smoke = true, Glow = true, Soak = true, Rime = true, Fur = true, Frost = true }
local SPARK_TEXTURES = { Mote = true, Star = true, Bolt = true, Bolt2 = true, Gas = true }
local SPARK_KINDS = { rise = true, twinkle = true, flicker = true, drift = true, spiral = true, orbit = true }
local SPARK_AT = { top = true, bottom = true, sides = true }
local SWIRL_BLEND = { Swirl = "ADD", Vortex = "BLEND", Ring = "ADD" } -- (the swirls' textures: arms and ring as light, clouds as paint)
local ORIGINAL = {} -- (LowHealthThemes.lua's, by key)
for _, theme in ipairs(ns.LOW_HEALTH_THEMES) do ORIGINAL[theme.key] = theme end
ns.LOW_HEALTH_MY_THEMES = {} -- (theirs, by name)
local builtFrom = {} -- (the profile's tables they were built from: another's are others)

local function Copy(value)
	if type(value) ~= "table" then return value end
	local copy = {}
	for k, v in pairs(value) do copy[k] = Copy(v) end
	return copy
end

-- A theme's fields, to keep as a player's: its sparks without the haze every theme gets.
local function FieldsOf(theme)
	local fields = {}
	for _, name in ipairs(THEME_FIELDS) do fields[name] = Copy(theme[name]) end
	local sparks = {}
	for _, info in ipairs(theme.sparks or {}) do
		if not info.haze then sparks[#sparks + 1] = Copy(info) end
	end
	fields.sparks = sparks
	fields.v = theme.v
	return fields
end

-- Saved fields as they can be drawn (they may come from a shared profile):
-- what isn't, left out.
local function Color(value)
	if type(value) ~= "table" then return nil end
	local color = {}
	for i = 1, 3 do
		local v = value[i]
		if type(v) ~= "number" or v ~= v then return nil end
		color[i] = math.max(0, math.min(1, v))
	end
	return color
end
local function Number(value, low, high)
	if type(value) ~= "number" or value ~= value then return nil end
	return math.max(low, math.min(high, value))
end
local function Range(value, low, high)
	if type(value) ~= "table" then return nil end
	local a, b = Number(value[1], low, high), Number(value[2], low, high)
	return a and b and { math.min(a, b), math.max(a, b) } or nil
end
local function Cleaned(fields)
	local clean = {}
	local edge = fields.edge
	for _, name in ipairs(EDGES) do
		if edge == name[1] then clean.edge = edge end
	end
	if OLD_EDGES[edge] then clean.edge = edge end
	clean.v = Number(fields.v, 1, ns.LOW_HEALTH_VERSION) -- (none: from before the redraw)
	clean.body, clean.glow = Color(fields.body), Color(fields.glow)
	clean.shadow, clean.flash = Color(fields.shadow) or { 0, 0, 0 }, Color(fields.flash) or { 1, 0, 0 }
	clean.glowAlpha = Number(fields.glowAlpha, 0, 1)
	clean.pulse, clean.bpm = Number(fields.pulse, 0, 3), Number(fields.bpm, 0.3, 2)
	local sparks = {}
	for _, info in ipairs(type(fields.sparks) == "table" and fields.sparks or {}) do
		if type(info) == "table" and SPARK_TEXTURES[info.tex] and SPARK_KINDS[info.kind] and #sparks < 4 then
			sparks[#sparks + 1] = { tex = info.tex, kind = info.kind, flat = info.flat == true or nil,
				at = SPARK_AT[info.at] and info.at or nil, color = Color(info.color) or { 1, 1, 1 },
				size = Range(info.size, 0.005, 0.8) or { 0.015, 0.03 }, life = Range(info.life, 0.1, 10) or { 1, 2 },
				speed = Number(info.speed, 0, 0.5), rate = Number(info.rate, 0, 200),
				hit = Range(info.hit, 0, 10) }
			if sparks[#sparks].hit then
				sparks[#sparks].hit = { math.floor(sparks[#sparks].hit[1]), math.floor(sparks[#sparks].hit[2]) }
			end
		end
	end
	clean.sparks = sparks
	local swirl = {}
	for _, info in ipairs(type(fields.swirl) == "table" and fields.swirl or {}) do
		if type(info) == "table" and SWIRL_BLEND[info.tex] and #swirl < MAX_SWIRLS then
			swirl[#swirl + 1] = { tex = info.tex, color = Color(info.color) or { 1, 1, 1 },
				alpha = Number(info.alpha, 0, 1) or 0.6, spin = Number(info.spin, -30, 30) or 6,
				reach = Number(info.reach, 0, 1) or 0.5 }
		end
	end
	clean.swirl = swirl
	local effect = type(fields.effect) == "table" and fields.effect
	if effect and ns.ScreenEffectById and ns.ScreenEffectById(effect.id) then
		clean.effect = { id = effect.id, alpha = Number(effect.alpha, 0, 1) or 1,
			reach = Number(effect.reach, 0, 1) or 0.5 }
	end
	return clean
end

-- A theme as fields say, over one of ours (its look, Blizzard art, who it's for).
local function Built(over, fields, extra)
	local theme = {}
	for k, v in pairs(over) do theme[k] = v end
	local clean = Cleaned(fields)
	for _, name in ipairs(THEME_FIELDS) do theme[name] = clean[name] end
	theme.v = clean.v
	if not clean.v then theme.look = over.oldLook end -- (made on the old theme: its defaults too)
	for k, v in pairs(extra) do theme[k] = v end
	ns.LowHealthHaze(theme)
	return theme
end

local themesReady -- (built once since login)
local function RebuildThemes()
	local edits = db and db.lowHealthThemeEdits
	local mine = db and db.lowHealthMyThemes
	builtFrom.edits, builtFrom.mine = edits, mine
	for i, theme in ipairs(ns.LOW_HEALTH_THEMES) do
		local original = ORIGINAL[theme.key]
		local own = type(edits) == "table" and edits[theme.key]
		-- (Feral wore Claws until the redraw: a version of Claws made then is Feral's
		-- too, till they put Feral's back as it comes (false).)
		if own == nil and theme.key == "prowl" and type(edits) == "table" and type(edits.claws) == "table"
			and not edits.claws.v then
			own = edits.claws
		end
		local built = type(own) == "table" and Built(original, own, { edited = true }) or original
		ns.LOW_HEALTH_THEMES[i] = built
		ns.LOW_HEALTH_THEME[theme.key] = built
	end
	for key, theme in pairs(ns.LOW_HEALTH_THEME) do
		if theme.mine then ns.LOW_HEALTH_THEME[key] = nil end
	end
	wipe(ns.LOW_HEALTH_MY_THEMES)
	for key, own in pairs(type(mine) == "table" and mine or {}) do
		if type(key) == "string" and key:match("^my%d+$") and type(own) == "table" then
			local name = type(own.name) == "string" and own.name ~= "" and ns.Utf8Cut(own.name, 40) or key
			local theme = Built(ORIGINAL[own.from] or ns.LOW_HEALTH_THEMES[1], own,
				{ key = key, name = name, mine = true, edited = false })
			theme.who = nil
			ns.LOW_HEALTH_THEME[key] = theme
			ns.LOW_HEALTH_MY_THEMES[#ns.LOW_HEALTH_MY_THEMES + 1] = theme
		end
	end
	table.sort(ns.LOW_HEALTH_MY_THEMES, function(a, b)
		if a.name:lower() ~= b.name:lower() then return a.name:lower() < b.name:lower() end
		return a.key < b.key
	end)
	wipe(themed)
	if screen then screen.shown = nil end
	themesReady = true
end

-- Built for the profile's tables now? (Switching profiles brings copies.)
local function CheckThemes()
	if db and (not themesReady or db.lowHealthThemeEdits ~= builtFrom.edits
		or db.lowHealthMyThemes ~= builtFrom.mine) then
		RebuildThemes()
	end
end
ns.VitalsThemesCurrent = CheckThemes

-- The dev copy's DEV SET DEFAULT: a theme's own defaults
-- (CinematicDB.vitalsThemeEdits[key].look), over its look as written, to be
-- written into LowHealthThemes.lua. (Its button was taken off the Style page,
-- 2026-11-04; defaults it saved before still apply. The old theme editor's
-- other edits stay saved but do nothing: nothing on the page shows them.)
local themeLookAsWritten = {} -- (by key: the look as LowHealthThemes.lua has it, or false)
local function ThemeEdited(key)
	local theme = ORIGINAL[key]
	if not theme then return end
	if themeLookAsWritten[key] == nil then themeLookAsWritten[key] = theme.look or false end
	local edits = CinematicDB and CinematicDB.vitalsThemeEdits and CinematicDB.vitalsThemeEdits[key]
	local look = edits and edits.look
	if look == nil then look = themeLookAsWritten[key] end
	theme.look = look or nil
	RebuildThemes()
end
ns.VitalsThemeEdited = ThemeEdited

-- Whether this client has a file: SetTexture says false for one it hasn't
-- (drawn, it'd be the game's bright green). Many of the game's screen effects
-- are retail's only. (A texture of its own, hidden: asking on one shown would
-- flash the green.) Classic clients don't always say, so there only the
-- game's files known to work count: /cine debug gameedge's first nine.
local FileLoads
do
	local CLASSIC_FILES = { [131140] = true, [131141] = true, [965906] = true, [965907] = true,
		[985799] = true, [1273707] = true, [1305137] = true, [1305138] = true, [1610628] = true }
	local probe
	function FileLoads(file)
		if not ns.isRetail and type(file) == "number" and not CLASSIC_FILES[file] then return false end
		if not probe then
			local holder = CreateFrame("Frame", nil, UIParent)
			holder:Hide()
			probe = holder:CreateTexture()
		end
		return probe:SetTexture(file) ~= false
	end
end

local function Approach(current, target, elapsed, duration)
	local step = duration > 0 and elapsed / duration or 1
	if current < target then
		return math.min(target, current + step)
	end
	return math.max(target, current - step)
end

local function Secret(value)
	return issecretvalue and issecretvalue(value)
end

-- Your health as a share (0-1); nil if the game won't say (secret).
local function HealthShare()
	local health, max = UnitHealth("player"), UnitHealthMax("player")
	if Secret(health) or Secret(max) or type(health) ~= "number" or type(max) ~= "number" then
		return nil
	end
	return max > 0 and health / max or 1
end

-- How far in the edges want to be (0-1) at a health share. prefix: whose
-- Starts and Full ("lowHealth", the edges', when nil). (The health bars'
-- own were here till 2026-11-17: Keep up's Fade to now.)
local function Thresholds(prefix)
	prefix = prefix or "lowHealth"
	local start = db[prefix .. "Start"]
	return start, math.min(db[prefix .. "Full"], start - 0.01)
end

-- The edges' ramp: how far in at a share of the way from Starts to Full
-- (even at 0; at 1 a quarter of the way in by halfway). Health bars: even.
local function Ramped(t, prefix)
	if prefix and prefix ~= "lowHealth" then return t end
	local ramp = db.lowHealthRamp or 0.5
	if ramp <= 0 then return t end
	return t ^ (1 + 3 * ramp)
end

local function LevelAt(share, prefix)
	local start, full = Thresholds(prefix)
	return Ramped(math.max(0, math.min(1, (start - share) / (start - full))), prefix)
end

-- Secret health (in combat on some clients): the game sets the overlay's
-- alpha from your health through this curve, and the edges stay at full
-- reach (no creep: only the fade). nil where there's no curve API.
-- A region's alpha from your health through a curve, the game's own number,
-- secret, straight into SetAlpha. (Called in a pcall, not made as a closure
-- each frame: two were, every frame while health is secret, 2026-11-11.)
local function SecretAlpha(region, curve)
	region:SetAlpha(UnitHealthPercent("player", true, curve))
end
local function SecretCurve(prefix)
	prefix = prefix or "lowHealth"
	if secretCurves[prefix] ~= nil then return secretCurves[prefix] end
	secretCurves[prefix] = false
	if not (C_CurveUtil and C_CurveUtil.CreateCurve and Enum.LuaCurveType and UnitHealthPercent) then
		return false
	end
	local ok, curve = pcall(C_CurveUtil.CreateCurve)
	if ok and curve then
		curve:SetType(Enum.LuaCurveType.Linear)
		local start, full = Thresholds(prefix)
		curve:AddPoint(0, 1)
		curve:AddPoint(full, 1)
		-- (the ramp, in steps between: the curve is straight lines)
		for i = 9, 1, -1 do -- (rising health)
			local t = i / 10
			curve:AddPoint(start - t * (start - full), Ramped(t, prefix))
		end
		curve:AddPoint(start, 0)
		curve:AddPoint(1, 0)
		secretCurves[prefix] = curve
	end
	return secretCurves[prefix]
end

-- Auto: your class's theme for the talent tree with the most points (the
-- spec, on clients with specs). No points yet: the class's own.
local function TreeWithMostPoints()
	if not (GetNumTalentTabs and GetTalentTabInfo) then return nil end
	-- (MoP Classic has it but errors "API unsupported".)
	local okTabs, tabs = pcall(GetNumTalentTabs)
	if not okTabs or type(tabs) ~= "number" then return nil end
	local best, bestPoints = nil, 0
	for i = 1, tabs do
		-- (Classic: name, icon, points...; later clients: id, name, description, icon, points...)
		local ok, a, _, c, _, e = pcall(GetTalentTabInfo, i)
		local points = ok and (type(a) == "number" and e or c)
		if type(points) == "number" and points > bestPoints then
			best, bestPoints = i, points
		end
	end
	return best
end

-- Forever: one spec a class (its number says nothing: 1 for everyone), and its
-- talents one trait tree, the three classic trees being groups in it
-- (TalentCalc.lua). Each tree's points and name, in the talents window's
-- order; nil on a client without them, false if they aren't there yet (just
-- logged in).
function ns.TalentTreePoints()
	if ns.isRetail or not (C_ClassTalents and C_ClassTalents.GetActiveConfigID and C_Traits
		and C_Traits.GetGroupDisplayInfoByTreeID) then
		return nil
	end
	local ok, points, names = pcall(function()
		local configID = C_ClassTalents.GetActiveConfigID()
		local config = configID and C_Traits.GetConfigInfo(configID)
		local treeID = config and config.treeIDs and config.treeIDs[1]
		if not treeID then return nil end
		local groups = C_Traits.GetGroupDisplayInfoByTreeID(treeID) or {}
		table.sort(groups, function(a, b) return a.orderIndex < b.orderIndex end)
		local counts, labels, byGroup = {}, {}, {}
		for i, group in ipairs(groups) do
			counts[i], labels[i], byGroup[group.groupID] = 0, group.displayName, i
		end
		for _, nodeID in ipairs(C_Traits.GetTreeNodes(treeID) or {}) do
			local info = C_Traits.GetNodeInfo(configID, nodeID)
			local rank = info and info.isVisible and (info.ranksPurchased or info.activeRank)
			if type(rank) == "number" and not Secret(rank) and rank > 0 then
				for _, groupID in ipairs(info.groupIDs or {}) do
					local tree = byGroup[groupID]
					if tree then
						counts[tree] = counts[tree] + rank
						break
					end
				end
			end
		end
		return counts, labels
	end)
	if ok and points and #points > 1 then return points, names end
	return false
end

-- Auto's pick has no talents to go by (the class's own sound, then).
local autoNoTree = false
-- Picked before your talents had loaded: when to look again. (Nothing says
-- when they do: tested on Forever, a pick at login stayed.)
local AUTO_AGAIN = 5
local TALENT_LEVEL = 10 -- (the first talent point's level)
local autoAgainAt
local autoZeroTries = 0 -- (looks in a row that found talents with no points: see AutoTheme)
-- (byClass, bySpec: our themes' lists, or Game art's.)
local function AutoTheme(byClass, bySpec, fallback)
	local _, class = UnitClass("player")
	local list = byClass[class]
	if not list then return fallback end
	local tree
	local points = ns.TalentTreePoints()
	if points then
		local most = 0
		for i, count in ipairs(points) do
			if count > most then tree, most = i, count end -- (a tie: the first tree)
		end
	else
		-- (MoP Classic: only C_SpecializationInfo's.)
		local getSpec = GetSpecialization
			or C_SpecializationInfo and C_SpecializationInfo.GetSpecialization
		if getSpec then
			local ok, spec = pcall(getSpec)
			if ok and type(spec) == "number" and spec > 0 then
				list = bySpec[class] or list
				tree = spec
			end
		end
		if not tree and not GetSpecialization then
			tree = TreeWithMostPoints()
		end
	end
	autoNoTree = not tree
	-- (Under level 10 there are no talents yet: no tree is the real answer,
	-- not one that hasn't loaded. A point spent anyway, or a level gained,
	-- picks again by the talent events.)
	local noTalentsYet = (UnitLevel("player") or 0) < TALENT_LEVEL
	-- (Talents there but none of them counted (no point spent, or the nodes
	-- not filled in yet): looked at again less and less often, then left to
	-- the talent events. Every 5 s forever, each look walking every talent
	-- node, was 29 KB/s of garbage, 2026-11-11.)
	local wait = AUTO_AGAIN
	if points and autoNoTree then
		autoZeroTries = autoZeroTries + 1
		wait = autoZeroTries <= 5 and AUTO_AGAIN * 2 ^ (autoZeroTries - 1) or nil
	end
	autoAgainAt = wait and (points == false or autoNoTree) and not noTalentsYet and GetTime() + wait or nil
	return tree and list[tree] or list.none or list[1]
end
local function AutoExpired()
	if autoAgainAt and GetTime() >= autoAgainAt then
		autoAgainAt, autoTheme, autoGameTheme = nil, nil, nil
	end
end
function ns.LowHealthAutoNoTree()
	ns.LowHealthAutoTheme()
	return autoNoTree
end

function ns.LowHealthAutoTheme()
	AutoExpired()
	autoTheme = autoTheme or AutoTheme(ns.LOW_HEALTH_CLASS_THEMES, ns.LOW_HEALTH_SPEC_THEMES, "blood")
	return autoTheme
end

-- Auto, Game art: the game's edge in your class and spec's colour.
function ns.LowHealthAutoGameTheme()
	AutoExpired()
	autoGameTheme = autoGameTheme
		or AutoTheme(ns.LOW_HEALTH_GAME_CLASS_THEMES, ns.LOW_HEALTH_GAME_SPEC_THEMES, "game_low")
	return autoGameTheme
end

local function WantedTheme(look)
	if demoTheme then return demoTheme end
	CheckThemes()
	local key = (look or Look()).lowHealthTheme
	if key == "autogame" then
		key = ns.LowHealthAutoGameTheme()
	elseif key == "auto" or not ns.LOW_HEALTH_THEME[key] then
		key = ns.LowHealthAutoTheme()
	end
	return ns.LOW_HEALTH_THEME[key] or ns.LOW_HEALTH_THEMES[1]
end

-- The theme the Style page's theme controls change: the one picked (Auto's
-- pick with Auto). None for a Game art one: the game's art is it.
function ns.VitalsEditedTheme()
	if not db then return nil end
	local theme = WantedTheme()
	return not theme.game and theme or nil
end

-- One of its fields set: one of ours becomes the player's version of it (all
-- its fields kept, the first time); theirs, in it.
function ns.SetVitalsThemeField(name, value)
	local theme = ns.VitalsEditedTheme()
	if not theme then return end
	local fields
	if theme.mine then
		fields = db.lowHealthMyThemes[theme.key]
	else
		fields = db.lowHealthThemeEdits[theme.key] or FieldsOf(theme)
		db.lowHealthThemeEdits[theme.key] = fields
	end
	fields[name] = Copy(value)
	RebuildThemes()
end

-- A theme of their own, picked: its key. Blank (Create theme: from the blank
-- theme, LowHealthThemes.lua) or, with copy, as the one shown is now (Copy theme).
function ns.CreateVitalsTheme(copy)
	local from = copy and ns.VitalsEditedTheme() or ns.LOW_HEALTH_THEME.blank or ns.LOW_HEALTH_THEMES[1]
	local n = 1
	while db.lowHealthMyThemes["my" .. n] do n = n + 1 end
	local fields = FieldsOf(from)
	fields.name = copy and L["%s copy"]:format(from.mine and from.name or L[from.name]) or L["New theme"]
	fields.from = from.mine and from.from or from.key
	local key = "my" .. n
	db.lowHealthMyThemes[key] = fields
	db.lowHealthTheme = key
	RebuildThemes()
	return key
end

function ns.RenameVitalsTheme(key, name)
	local fields = db.lowHealthMyThemes[key]
	if fields and name ~= "" then
		fields.name = name
		RebuildThemes()
	end
end

-- Theirs gone (the page back to Auto if it was picked); or ours back as it comes.
function ns.DeleteVitalsTheme(key)
	db.lowHealthMyThemes[key] = nil
	if db.lowHealthTheme == key then db.lowHealthTheme = "auto" end
	RebuildThemes()
end

-- Sharing a theme (Share and Import beside the theme): "CINEV1:" (V for
-- Vitals) and its name, the theme of ours it started as (for its look and
-- Blizzard art) and its fields, the same base64 as a profile (Share.lua).
-- Read back as data and cleaned like a profile's (Cleaned); added as one of
-- theirs. The page's settings (Strength, Reach...) aren't in it.
function ns.ExportVitalsTheme(theme)
	local fields = FieldsOf(theme)
	fields.name = theme.mine and theme.name or L[theme.name]
	-- (Theirs, built, don't carry it: their saved fields do.)
	local own = theme.mine and db.lowHealthMyThemes[theme.key]
	fields.from = own and own.from or theme.key
	fields.who = UnitName("player")
	return ns.PackShared("CINEV", 1, fields)
end

-- What a pasted theme holds: { name, from, who, fields }, or nil and why (text).
function ns.ReadSharedVitalsTheme(text)
	local data, why = ns.UnpackShared("CINEV", 1, text)
	if not data then
		return nil, why == "newer" and L["This is from a newer Cinematic: update it to add this one."]
			or why == "other" and L["That isn't a Vitals theme."]
			or why == "broken" and L["That isn't the whole thing. Copy it again, all of it."] or nil
	end
	local from = ORIGINAL[data.from]
	if not from or from.game then from = ns.LOW_HEALTH_THEMES[1] end
	local fields = Cleaned(data)
	fields.from = from.key
	fields.name = ns.CleanSharedText(data.name, 40) or L["Shared theme"]
	return { name = fields.name, from = from, who = ns.CleanSharedText(data.who, 48), fields = fields }
end

-- One of theirs, picked: its key.
function ns.AddVitalsTheme(info)
	local n = 1
	while db.lowHealthMyThemes["my" .. n] do n = n + 1 end
	local key = "my" .. n
	db.lowHealthMyThemes[key] = Copy(info.fields)
	db.lowHealthTheme = key
	RebuildThemes()
	SyncThemeLook(WantedTheme())
	return key
end

function ns.ResetVitalsTheme(key)
	db.lowHealthThemeEdits[key] = nil
	if key == "prowl" then db.lowHealthThemeEdits[key] = false end -- (not Claws' again: RebuildThemes)
	RebuildThemes()
	-- (Its look with it: one made before the redraw had the old look's numbers on the page, and they stayed under
	-- the new art. What the player set themselves stays. B160.)
	ns.ResyncVitalsLook()
end

-- After settings are put back wholesale (a page's Reset, a profile loaded or
-- reset): those back at their defaults take the shown theme's own again.
-- (SyncThemeLook alone skips a theme already put on, so they stayed plain.)
-- reset: they asked for the defaults, so none at one is a choice of theirs.
function ns.ResyncVitalsLook(reset)
	db = db or ns.GetDB()
	if db then SyncThemeLook(WantedTheme(), true, reset) end
end

-- A drawer's textures, in parent (the screen's overlay, or the preview).
local function NewDrawer(parent)
	local d = { frame = parent, sparks = {}, reach = 0, reachSides = 0, artScale = ART_OUT, artScaleSides = ART_OUT,
		level = 0, flash = 0, beat = 0 }
	d.body = parent:CreateTexture(nil, "BORDER")
	d.body:SetPoint("CENTER")
	d.glow = parent:CreateTexture(nil, "BORDER", nil, 1)
	d.glow:SetPoint("CENTER")
	d.glow:SetBlendMode("ADD")
	d.ripple = parent:CreateTexture(nil, "BORDER", nil, 1)
	d.ripple:SetPoint("CENTER")
	d.ripple:SetBlendMode("ADD")
	d.ripple:Hide()
	-- (Blizzard art over ours, under the sparks.)
	d.theirs = parent:CreateTexture(nil, "BORDER", nil, 1)
	d.theirs:SetPoint("CENTER")
	d.theirs:Hide()
	d.theirsWave = parent:CreateTexture(nil, "BORDER", nil, 1)
	d.theirsWave:SetPoint("CENTER")
	d.theirsWave:Hide()
	d.theirs2 = parent:CreateTexture(nil, "BORDER", nil, 1) -- (the second pattern, over the first)
	d.theirs2:SetPoint("CENTER")
	d.theirs2:Hide()
	d.drifted = { 0, 0, 0, 0 } -- (how far each pattern has drifted: the first's across and down, the second's)
	d.edges = ns.CreateVignette(parent)
	-- (The shadow under everything: over the art, it hid it.)
	for _, piece in pairs(d.edges) do
		piece:SetDrawLayer("BACKGROUND", -8)
	end
	d.grade = parent:CreateTexture(nil, "BACKGROUND", nil, -7)
	d.grade:SetAllPoints(parent)
	d.grade:SetTexture("Interface\\Buttons\\WHITE8X8")
	d.grade:SetBlendMode("MOD")
	d.grade:Hide()
	-- (A game effect: its own frame, over the art.)
	if ns.NewScreenEffect then
		d.effect = ns.NewScreenEffect(parent)
		d.effect:Hide()
	end
	-- (The swirl over the shadow and grade, under the art.)
	d.swirls = {}
	for i = 1, MAX_SWIRLS do
		local tex = parent:CreateTexture(nil, "BACKGROUND", nil, -6 + i)
		tex:SetPoint("CENTER")
		tex:Hide()
		d.swirls[i] = { tex = tex, angle = math.random() * 2 * math.pi }
	end
	-- (Rising heat over the art, under the sparks; cut to the bottom by a mask
	-- of its own, where the client has masks.)
	d.heat = {}
	if parent.CreateMaskTexture then
		d.heatMask = parent:CreateMaskTexture()
		d.heatMask:SetTexture(ART .. "HeatMask", "CLAMP", "CLAMP")
		d.heatMask:SetPoint("BOTTOMLEFT", parent)
		d.heatMask:SetPoint("BOTTOMRIGHT", parent)
		d.heatMask:SetHeight(1)
		for i = 1, #HEAT_LAYERS do
			local tex = parent:CreateTexture(nil, "BORDER", nil, 1)
			tex:SetAllPoints(parent)
			tex:SetTexture(ART .. "Heat", "REPEAT", "REPEAT")
			tex:SetBlendMode("ADD")
			tex:AddMaskTexture(d.heatMask)
			tex:Hide()
			d.heat[i] = { tex = tex, rise = math.random() }
		end
	end
	for i = 1, MAX_SPARKS do
		local tex = parent:CreateTexture(nil, "BORDER", nil, 2)
		tex:Hide()
		d.sparks[i] = { tex = tex }
	end
	return d
end

local function Create()
	frame = CreateFrame("Frame", nil, UIParent)
	ns.CoverWorld(frame)
	frame:SetFrameStrata("BACKGROUND")
	-- (Over the tint, else the zone's color and its vignette dulled the art on
	-- the screen but not in the preview; under the letterbox.)
	frame:SetFrameLevel(1)
	frame:EnableMouse(false)
	ns.AddOverlay(frame)
	screen = NewDrawer(frame)
	screen.isScreen = true
	-- (The portal: a model frame over the screen's art, the dev copy's only for now.
	-- Not in the preview: a model frame isn't cut to the preview's edges.)
	if ns.isDev then
		screen.portal = CreateFrame("PlayerModel", nil, frame)
		screen.portal:SetAllPoints(frame)
		screen.portal:EnableMouse(false)
		screen.portal:Hide()
	end
	frame:Hide()
	-- (Its own frame, not under UIParent, so it runs with the UI hidden too.)
	driver = CreateFrame("Frame")
	driver:Hide()
end

local function ClearSparks(d)
	for _, spark in ipairs(d.sparks) do
		spark.born = nil
		spark.tex:Hide()
	end
end

-- The tester's layers: a mask on a texture (which: "edgeMask" or
-- "centerMask"), or off (file nil). CLAMP: past a mask's own edges, its edge
-- (shown) carries on, so a small centre mask hides only the middle.
local CENTER_MASK = 4541187 -- (the game's soft rounded frame: clear in the middle)
local function Masked(tex, which, file)
	local mask = tex[which]
	if file and not mask then
		local owner = tex:GetParent()
		if not owner.CreateMaskTexture then return end
		mask = owner:CreateMaskTexture()
		tex[which] = mask
	end
	if not mask then return end
	if file then
		mask:SetTexture(file, "CLAMP", "CLAMP")
		if which == "edgeMask" then mask:SetAllPoints(tex) else mask:SetPoint("CENTER", tex) end
		if not tex[which .. "On"] then tex:AddMaskTexture(mask) end
	elseif tex[which .. "On"] then
		tex:RemoveMaskTexture(mask)
	end
	tex[which .. "On"] = file and true or nil
end

-- (Each frame, as the art's size changes: the centre hole's, by its share.)
local function SizeMasks(tex, w, h)
	local layers = type(gameArtTest) == "table" and gameArtTest
	if layers and layers.center and tex.centerMaskOn then
		tex.centerMask:SetSize(w * layers.center, h * layers.center)
	end
end

-- What Blizzard art shows for a theme: the look's pattern, mask and colors,
-- or the theme's pick and the pattern's own. A file this client hasn't: the
-- game's red edge, tinted (Classic has few); a mask it hasn't: the wispy frame
-- if it has that, else the red edge again. No pick (a Game art theme): the red edge.
local function TheirsPick(wanted, look)
	local pick = wanted.theirs
	local file = look.lowHealthGamePattern
	if file == "auto" then file = pick and pick[1] or ns.LOW_HEALTH_BLIZZ_EDGE end
	if type(file) ~= "number" then file = ns.LOW_HEALTH_BLIZZ_EDGE end
	if not pick then pick = { file, own = false } end
	local pattern = ns.LOW_HEALTH_BLIZZ_PATTERN[file] or { file }
	local mask = look.lowHealthGameMask
	if mask == "auto" then mask = pattern.mask elseif mask == "none" then mask = nil end
	local own = pattern.own
	if look.lowHealthGamePattern == "auto" and pick and pick.own ~= nil then own = pick.own end
	if look.lowHealthGameColors ~= "auto" then own = look.lowHealthGameColors == "own" end
	local edge = { ns.LOW_HEALTH_BLIZZ_EDGE, nil, 1, false, false }
	if not FileLoads(file) then return edge end
	if mask and not FileLoads(mask) then
		mask = FileLoads(1305138) and 1305138 or nil -- (the wispy frame)
		if not mask then return edge end
	end
	-- The second pattern (a theme's pick with Auto): over the first, cut by its mask,
	-- in the theme's color unless it's one in its own; not over an edge (it has no mask).
	local second = look.lowHealthGamePattern2
	if second == "auto" then second = pick.second end
	local other = type(second) == "number" and second ~= file and mask and FileLoads(second)
		and (ns.LOW_HEALTH_BLIZZ_PATTERN[second] or { second }) or nil
	return { file, mask, pattern.tiles or 1, own and true or false, pattern.paint and true or false,
		drift = not pattern.still and (pattern.drift or DRIFT) or nil,
		second = other and { file = second, tiles = other.tiles or 1, own = other.own and true or false,
			drift = not other.still and (other.drift or DRIFT) or nil } }
end

-- Sets a drawer's textures up for a theme (its art and glow, and Blizzard
-- art's layer as the look says).
local function UseTheme(d, wanted, look)
	d.shown = wanted
	ClearSparks(d)
	local body, glow, ripple, theirs, theirsWave = d.body, d.glow, d.ripple, d.theirs, d.theirsWave
	body:SetPoint("CENTER") -- (a sloshing theme's rocking, undone)
	glow:SetPoint("CENTER")
	theirs:SetPoint("CENTER")
	-- (Only art there's a file for: an edge with no art or glow of its own (Glow
	-- has no art, Fur no glow) shows none, not the game's green.)
	d.hasBody = wanted.edge and wanted.body and FileLoads(ART .. wanted.edge) or false
	d.hasGlow = wanted.edge and wanted.glow and FileLoads(ART .. wanted.edge .. "Glow") or false
	if d.hasBody then
		body:SetTexture(ART .. wanted.edge)
	end
	if d.hasGlow then
		glow:SetTexture(ART .. wanted.edge .. "Glow")
		glow:SetBlendMode("ADD")
	end
	body:SetDesaturated(false)
	body:SetBlendMode("BLEND")
	glow:SetDesaturated(false)
	ripple:Hide()
	-- (A Game art theme's, or the debug test's over any, on the screen.)
	local tested = d.isScreen and gameArtTest
	d.gameArt = tested or wanted.game or false
	local layers = d.gameArt and type(tested) == "table" and tested
	for _, tex in ipairs({ body, glow, ripple }) do
		tex:SetTexCoord(0, 1, 0, 1)
		Masked(tex, "edgeMask", layers and layers.mask)
		Masked(tex, "centerMask", layers and layers.center and CENTER_MASK)
	end
	if d.gameArt then
		-- (The tester's pattern tiles: square, so as many down as fit.)
		local across = layers and layers.tiles or 1
		local down = across * ns.CoverRatio()
		for _, tex in ipairs({ body, glow, ripple }) do
			if layers then
				tex:SetTexture(layers.pattern, "REPEAT", "REPEAT")
				tex:SetTexCoord(0, across, 0, down)
			else
				tex:SetTexture(GAME_EDGE)
			end
			-- (it's red: grey, then the theme's colour; the tester's Own
			-- colors: the file as it is)
			tex:SetDesaturated(not (layers and layers.own))
		end
		-- (Light on black, as the game draws it: as paint, its black middle
		-- covered the screen.)
		body:SetBlendMode(layers and layers.paint and "BLEND" or "ADD")
	end
	-- (The model loaded again only for another file: every setting changed sets
	-- the theme up again, each step of a slider dragged, and loading blinked it out.)
	if d.portal then
		local file = wanted.portal and wanted.portal.file
		if file ~= d.portalFile then
			d.portal:ClearModel()
			if file then
				d.portal:SetModel(file)
				d.portal:SetFacing(0)
			end
			d.portalFile = file
		end
		if not file then d.portal:Hide() end
	end
	-- (The game effect: set up for the theme's, or off; none where the client hasn't its files.)
	if d.effect then
		local fx = wanted.effect and ns.PageOn(ns.VITALS_TABS.effect) and ns.ScreenEffectById(wanted.effect.id)
		d.effectOn = fx and d.effect:Set(fx, { edge = ns.SCREEN_EFFECT_EDGES[fx.id] }) or false
		if not d.effectOn then d.effect:Hide() end
	end
	for i, swirl in ipairs(d.swirls) do
		local info = wanted.swirl and wanted.swirl[i]
		swirl.info = info
		if info then
			swirl.tex:SetTexture(ART .. info.tex)
			swirl.tex:SetBlendMode(SWIRL_BLEND[info.tex])
		else
			swirl.tex:Hide()
		end
	end
	-- Blizzard art's layer (not while the dev page's tester shows its own).
	d.pick = not tested and TheirsPick(wanted, look) or nil
	if d.pick then
		local file, mask, tiles, own, paint = unpack(d.pick, 1, 5)
		local down = tiles * ns.CoverRatio()
		for _, tex in ipairs({ theirs, theirsWave }) do
			tex:SetTexture(file, "REPEAT", "REPEAT")
			tex:SetTexCoord(0, tiles, 0, file == ns.LOW_HEALTH_BLIZZ_EDGE and 1 or down)
			tex:SetDesaturated(not own)
			Masked(tex, "edgeMask", mask)
			Masked(tex, "centerMask", nil)
		end
		theirs:SetBlendMode(paint and "BLEND" or "ADD")
		theirsWave:SetBlendMode("ADD")
		local second = d.pick.second
		if second then
			d.theirs2:SetTexture(second.file, "REPEAT", "REPEAT")
			d.theirs2:SetDesaturated(not second.own)
			d.theirs2:SetBlendMode("ADD")
			Masked(d.theirs2, "edgeMask", mask)
		else
			d.theirs2:Hide()
		end
	else
		theirs:Hide()
		theirsWave:Hide()
		d.theirs2:Hide()
	end
end

-- A heartbeat: a strong beat and a softer one just after (0-1).
local function Between(range)
	return range[1] + (range[2] - range[1]) * math.random()
end

-- Where a spark starts (shares of the screen across and down), about where
-- the shadow reaches now: by the top or bottom edge, the sides, or any.
-- spread: anywhere along the edge, corners too (else not the last tenths).
local function Place(at, reach, sides, spread)
	local along = spread and math.random() or 0.1 + 0.8 * math.random()
	local side = at == "top" and 1 or at == "bottom" and 2 or at == "sides" and math.random(3, 4)
		or math.random(4)
	local inset = (side <= 2 and reach or sides) * (0.4 + 0.7 * math.random())
	if side == 1 then return along, inset end
	if side == 2 then return along, 1 - inset end
	-- (Left and right: the reach is a share of the width there, and screens are wide.)
	if side == 3 then return inset * 0.6, along end
	return 1 - inset * 0.6, along
end

local function Spark(d, info)
	for _, spark in ipairs(d.sparks) do
		if not spark.born then
			spark.info = info
			spark.born, spark.life, spark.size = GetTime(), Between(info.life), Between(info.size)
			-- (Gas stays over the edges, where it blends in: alone further in, it
			-- looked pasted on.)
			local gas = info.kind == "drift"
			local share = gas and GAS_REACH or 1
			spark.x, spark.y = Place(info.at, d.reach * share, d.reachSides * share, gas)
			spark.phase = math.random() * 2 * math.pi
			-- (Spiraling and orbiting: the way the theme's swirl turns, or its arms' way.)
			local swirl = d.shown and d.shown.swirl and d.shown.swirl[1]
			spark.dir = swirl and swirl.spin < 0 and -1 or 1
			spark.tex:SetRotation(0)
			spark.tex:SetTexture(ART .. info.tex)
			spark.tex:SetBlendMode(info.flat and "BLEND" or "ADD")
			-- (mirrored now and then)
			if math.random() < 0.5 then spark.tex:SetTexCoord(0, 1, 0, 1) else spark.tex:SetTexCoord(1, 0, 0, 1) end
			return
		end
	end
end

-- A drawer's sparks: a big hit's (the theme's for a hit), and those that
-- come now and then (more the further in).
local function Sparking(d, look, elapsed, hit)
	local list = look.lowHealthSparks and d.level > 0.05 and d.shown and d.shown.sparks
	if not list then return end
	for _, info in ipairs(list) do
		if hit then
			for _ = 1, info.hit and math.random(info.hit[1], info.hit[2]) or 0 do Spark(d, info) end
		end
		if info.rate and math.random() < info.rate / 60 * elapsed * d.level then Spark(d, info) end
	end
end

-- The sparks now. flicker: on and off, fading out; twinkle: fading in and
-- out; rise: floating up, swaying, fading in and out; drift: billowing in
-- a little toward the middle, growing, fading in slowly and out; spiral:
-- winding in toward the middle the way the swirl turns, spinning, fading in
-- and out; orbit: circling the middle the same way, twinkling.
local function AnimateSparks(d, now, width, height, alpha)
	for _, spark in ipairs(d.sparks) do
		if spark.born then
			local t, info = now - spark.born, spark.info
			if t >= spark.life then
				spark.born = nil
				spark.tex:Hide()
			else
				local a
				local x, y, size = spark.x, spark.y, spark.size
				if info.kind == "flicker" then
					a = (math.sin(t * 55 + spark.phase) > -0.4 and 1 or 0.15) * (1 - t / spark.life)
				elseif info.kind == "twinkle" then
					a = math.sin(math.pi * t / spark.life)
				elseif info.kind == "drift" then
					local share = t / spark.life
					x, y = x + (0.5 - x) * GAS_DRIFT * share, y + (0.5 - y) * GAS_DRIFT * share
					size = size * (1 + 0.5 * share)
					a = math.min(1, t / (FADE_IN * 2), (spark.life - t) / FADE_END)
				elseif info.kind == "spiral" or info.kind == "orbit" then
					-- (Round the middle in pixels, so the path is round on a wide
					-- screen; screen angles: down is positive, so the swirl's way
					-- (counterclockwise to the eye) is down the angles.)
					local share = t / spark.life
					local dx, dy = (x - 0.5) * width, (y - 0.5) * height
					local r, turn = math.sqrt(dx * dx + dy * dy), math.atan2(dy, dx)
					if info.kind == "spiral" then
						r = r * (1 - SPIRAL_IN * share * share)
						turn = turn - spark.dir * SPIRAL_TURN * 2 * math.pi * share
						a = math.min(1, t / FADE_IN, (spark.life - t) / FADE_END)
					else
						turn = turn - spark.dir * ORBIT_SPEED * t
						a = math.sin(math.pi * share)
					end
					x, y = 0.5 + r * math.cos(turn) / width, 0.5 + r * math.sin(turn) / height
					spark.tex:SetRotation(-turn)
				else
					y = y - (info.speed or 0.1) * t
					x = x + math.sin(spark.phase + t * 2) * 0.008
					a = math.min(1, t / FADE_IN, (spark.life - t) / FADE_END)
				end
				local px = size * height
				spark.tex:ClearAllPoints()
				spark.tex:SetPoint("CENTER", d.frame, "TOPLEFT", x * width, -y * height)
				spark.tex:SetSize(px, px)
				local color = info.color
				spark.tex:SetVertexColor(color[1], color[2], color[3], alpha * a)
				spark.tex:Show()
			end
		end
	end
end

local function Heartbeat(phase)
	local p = phase % 1
	local first = math.exp(-((p - 0.05) / 0.05) ^ 2)
	local second = 0.6 * math.exp(-((p - 0.28) / 0.06) ^ 2)
	return math.max(first, second)
end

-- A drawer's heartbeat, elapsed seconds on (its beat moves on): how far in
-- with the beat's push (k), and the heartbeat now (0-1).
local function Beat(d, look, elapsed)
	local k, heart = d.level, 0
	if look.lowHealthPulse and d.level > 0 then
		local bpm = (look.lowHealthBpmSlow + (look.lowHealthBpmFast - look.lowHealthBpmSlow) * d.level)
			* (d.shown.bpm or 1)
		d.beat = (d.beat + elapsed * bpm / 60) % 1
		heart = Heartbeat(d.beat)
		k = d.level * (1 + look.lowHealthPulseAmount * (d.shown.pulse or 1) * heart)
	end
	-- (A flash with the edges out still shows a little at the edges.)
	return math.max(k, d.flash * 0.35), heart
end

-- An art's color as Brightness (lowHealthBrightness) says: at half as set,
-- down toward black at 0, up toward white at full (not all the way: it'd be
-- a white wash).
-- An art's size (screens) for its reach, c as far in as the edges are:
-- from past the edges in to as far as the reach says. (Not a closure in
-- Apply: one was made every frame, 2026-11-11.)
local function ArtScale(reach, c, over)
	local deep = ART_SHALLOWEST + (ART_DEEPEST - ART_SHALLOWEST) * reach
	return math.max(1, ART_OUT + (deep - ART_OUT) * c - over * 0.05)
end

local function Lit(color, bright)
	local t = bright * 2 - 1
	if t >= 0 then
		t = t * 0.6
		return color[1] + (1 - color[1]) * t, color[2] + (1 - color[2]) * t, color[3] + (1 - color[3]) * t
	end
	return color[1] * (1 + t), color[2] * (1 + t), color[3] * (1 + t)
end

-- Draws a drawer as the look says. k: how far in (0 none, 1 full; a little
-- more on a beat or a flash); heart: the heartbeat now (0-1). Gives the
-- shadow's reach.
local function Apply(d, look, k, fade, heart, secret)
	local shown, flash, level, beat = d.shown, d.flash, d.level, d.beat
	local body, glow, ripple, theirs, theirsWave = d.body, d.glow, d.ripple, d.theirs, d.theirsWave
	local gameArt = d.gameArt
	local c = math.min(1, k)
	c = c * c * (3 - 2 * c)
	local over = math.max(0, k - 1)
	local width, height = d.frame:GetWidth(), d.frame:GetHeight()
	local size = EDGE_START + (look.lowHealthReach - EDGE_START) * c + over * 0.1
	local sides = EDGE_START + (look.lowHealthReachSides - EDGE_START) * c + over * 0.1
	local alpha = math.min(1, look.lowHealthDark * c + flash * (look.lowHealthFlashDark or 0.35)) * fade
	-- The shadow: the theme's colour (as far as Shadow tint says), toward its
	-- flash colour in a flash (as far as Flash color says).
	local shadow, flashColor = shown.shadow, shown.flash
	local flashTint = flash * (look.lowHealthFlashTint or 0.6)
	for i = 1, 3 do
		local v = shadow[i] * look.lowHealthRed
		shadowColor[i] = v + (flashColor[i] - v) * flashTint
	end
	ns.SetVignette(d.edges, size, alpha, shadowColor[1], shadowColor[2], shadowColor[3], width, height, sides)
	-- The grade: by how far in the edges are, not their throb (the world
	-- shouldn't pulse). Not with secret health: the game's alpha may not fade
	-- a multiplying layer, so it would stay at full.
	-- (As strong as Strength: none at 0, all the way at full.)
	local strength = look.lowHealthStrength or 0.5
	local graded = strength > 0 and level > 0 and not secret
	if graded then
		local g = level * level * (3 - 2 * level) * strength * fade
		local tint = shown.flash
		local r, gr, b
		for i = 1, 3 do
			local target = GRADE_GREY[i] + (tint[i] - GRADE_GREY[i]) * GRADE_TINT
			local v = 1 + (target - 1) * g
			if i == 1 then r = v elseif i == 2 then gr = v else b = v end
		end
		d.grade:SetVertexColor(r, gr, b)
	end
	d.grade:SetShown(graded)
	-- The art: ours, Blizzard's, or both, closing in together.
	-- (Each while its opacity's above none.)
	local ours, blizz = look.lowHealthBloodAlpha > 0, look.lowHealthGameAlpha > 0 and d.pick
	local artScale, artSides = d.artScale, d.artScaleSides
	local bright = look.lowHealthBrightness or 0.5
	local sway = shown.sway
	-- (a little bigger while it rocks, so its edges never come on screen)
	local pad = sway and 4 * SWAY * sway or 0
	if (ours or blizz) and c > 0 then
		-- (Down by the top and bottom's reach, across by the sides'.)
		artScale, artSides = ArtScale(look.lowHealthBloodReach, c, over), ArtScale(look.lowHealthBloodReachSides, c, over)
		d.artScale, d.artScaleSides = artScale, artSides
		local theirsScale = ArtScale(look.lowHealthGameReach, c, over)
		local theirsSides = ArtScale(look.lowHealthGameReachSides, c, over)
		-- Sloshing (liquid themes): the art rocks slowly side to side and up and down.
		if sway then
			local now = GetTime()
			local sx = math.sin(now * 1.3) * sway * SWAY * height
			local sy = math.sin(now * 0.9 + 1) * sway * SWAY * 0.6 * height
			body:SetPoint("CENTER", sx, sy)
			glow:SetPoint("CENTER", sx, sy)
			theirs:SetPoint("CENTER", sx, sy)
		end
		local waveAt = look.lowHealthPulse and beat or GetTime() % 1 -- (each beat's wave, or each second's)
		-- Blizzard art: in its own colors or the theme's, brighter on a beat
		-- and in a flash; and its wave creeping in from past the edges.
		if blizz then
			-- (The theme's color: a bright one, as it's added on as light: the glow's,
			-- else the flash's; a smoke theme's art color is near black.)
			local r, g, b = Lit(d.pick[4] and WHITE or shown.glow or shown.flash or shown.body or WHITE, bright)
			local a = look.lowHealthGameAlpha * math.min(1, c * 3) * fade * (0.85 + 0.25 * heart + 0.3 * flash)
			-- (Drifting: the pattern slides under its mask, which stays put.)
			local now = GetTime()
			local spent = now - (d.driftAt or now)
			d.driftAt = now
			local pick, drifted = d.pick, d.drifted
			if look.lowHealthGameDrift and pick.drift then
				local down = pick[3] * ns.CoverRatio()
				drifted[1] = (drifted[1] + pick.drift[1] * spent) % 1
				drifted[2] = (drifted[2] + pick.drift[2] * spent) % 1
				theirs:SetTexCoord(drifted[1], drifted[1] + pick[3], drifted[2], drifted[2] + down)
				theirsWave:SetTexCoord(drifted[1], drifted[1] + pick[3], drifted[2], drifted[2] + down)
			end
			theirs:SetSize(width * (theirsSides + pad), height * (theirsScale + pad))
			theirs:SetVertexColor(r, g, b, math.min(1, a))
			theirs:Show()
			local second = pick.second
			if second then
				local drift = look.lowHealthGameDrift and second.drift
				if drift then
					drifted[3] = (drifted[3] + drift[1] * spent) % 1
					drifted[4] = (drifted[4] + drift[2] * spent) % 1
				end
				local across = second.tiles
				d.theirs2:SetTexCoord(drifted[3], drifted[3] + across, drifted[4],
					drifted[4] + across * ns.CoverRatio())
				local r2, g2, b2 = r, g, b
				if second.own then r2, g2, b2 = Lit(WHITE, bright) end
				d.theirs2:SetSize(width * (theirsSides + pad), height * (theirsScale + pad))
				d.theirs2:SetVertexColor(r2, g2, b2, math.min(1, a * SECOND_ALPHA))
				d.theirs2:Show()
			else
				d.theirs2:Hide()
			end
			if look.lowHealthRipple then
				local wave = RIPPLE_SPAN * (1 - waveAt)
				theirsWave:SetSize(width * (theirsSides + pad + wave), height * (theirsScale + pad + wave))
				theirsWave:SetVertexColor(r, g, b, math.min(1, a) * RIPPLE_ALPHA * math.sin(math.pi * waveAt))
				theirsWave:Show()
			else
				theirsWave:Hide()
			end
		else
			theirs:Hide()
			theirsWave:Hide()
			d.theirs2:Hide()
		end
	else
		theirs:Hide()
		theirsWave:Hide()
		d.theirs2:Hide()
	end
	if look.lowHealthSparks and c > 0 then
		AnimateSparks(d, GetTime(), width, height, look.lowHealthBloodAlpha * math.min(1, c * 2) * fade)
	else
		ClearSparks(d)
	end
	if ours and c > 0 then
		local artAlpha = look.lowHealthBloodAlpha * math.min(1, c * 3) * fade
		-- (Game art: the theme's art colour or its glow's, for both.)
		local edged = shown.edge or gameArt
		local color = shown.body or gameArt and shown.glow
		local own = gameArt and d.isScreen and type(gameArtTest) == "table" and gameArtTest.own and WHITE
		color = color and own or color
		if color and edged and (gameArt or d.hasBody) then
			body:SetSize(width * (artSides + pad), height * (artScale + pad))
			SizeMasks(body, width * (artSides + pad), height * (artScale + pad))
			local r, g, b = Lit(color, bright)
			body:SetVertexColor(r, g, b, artAlpha)
			body:Show()
		else
			body:Hide()
		end
		color = shown.glow or gameArt and shown.body
		color = color and own or color
		if color and edged and (gameArt or d.hasGlow) then
			glow:SetSize(width * (artSides + pad), height * (artScale + pad))
			SizeMasks(glow, width * (artSides + pad), height * (artScale + pad))
			-- (brighter on a beat and in a flash)
			local a = artAlpha * (shown.glowAlpha or 1) * (0.8 + 0.3 * heart + 0.4 * flash)
			local r, g, b = Lit(color, bright)
			glow:SetVertexColor(r, g, b, math.min(1, a))
			glow:Show()
		else
			glow:Hide()
		end
		if gameArt and color and look.lowHealthRipple then
			-- A wave creeping in from past the edges on each beat (each second
			-- with no heartbeat), brightest halfway.
			local p = look.lowHealthPulse and beat or GetTime() % 1
			local wave = pad + RIPPLE_SPAN * (1 - p)
			ripple:SetSize(width * (artSides + wave), height * (artScale + wave))
			SizeMasks(ripple, width * (artSides + wave), height * (artScale + wave))
			local r, g, b = Lit(color, bright)
			ripple:SetVertexColor(r, g, b, artAlpha * RIPPLE_ALPHA * math.sin(math.pi * p))
			ripple:Show()
		else
			ripple:Hide()
		end
	else
		body:Hide()
		glow:Hide()
		ripple:Hide()
	end
	-- The rising heat: up from the bottom, higher the weaker you are, flickering
	-- and brighter on a beat.
	local heatInfo = shown.heat
	local heatAlpha = heatInfo and look.lowHealthHeat and c > 0 and heatInfo.alpha * look.lowHealthBloodAlpha
		* math.min(1, c * 2) * fade or 0
	if heatAlpha > 0 and d.heatMask then
		local t = GetTime()
		local spentHeat = t - (d.heatAt or t)
		d.heatAt = t
		local reach = Scaled(heatInfo.reach or 1, look.lowHealthReachAll or 0.5, REACHES.lowHealthBloodReach)
		d.heatMask:SetHeight(math.max(1, height * (HEAT_LOW + (HEAT_HIGH - HEAT_LOW) * c) * reach))
		local flicker = 0.8 + 0.12 * math.sin(t * 9) + 0.08 * math.sin(t * 14.3 + 1)
		local r, g, b = Lit(heatInfo.color, bright)
		for i, layer in ipairs(d.heat) do
			local how = HEAT_LAYERS[i]
			layer.rise = (layer.rise + how.speed * spentHeat) % 1
			local down = how.tiles * height / math.max(1, width)
			layer.tex:SetTexCoord(0, how.tiles, layer.rise, layer.rise + down)
			layer.tex:SetVertexColor(r, g, b, math.min(1, heatAlpha * how.alpha * flicker * (1 + 0.3 * heart)))
			layer.tex:Show()
		end
	else
		d.heatAt = nil
		for _, layer in ipairs(d.heat) do layer.tex:Hide() end
	end
	-- The swirl: each layer turning (quicker as you weaken), its clear middle
	-- closing in from past the corners.
	local now = GetTime()
	local spun = now - (d.swirlAt or now)
	d.swirlAt = now
	local swirlAlpha = look.lowHealthSwirlAlpha or 0
	local corner = 0.5 * math.sqrt(width * width + height * height)
	for _, swirl in ipairs(d.swirls) do
		local info = swirl.info
		if info and swirlAlpha > 0 and c > 0 then
			swirl.angle = (swirl.angle + spun * info.spin / 60 * 2 * math.pi * (0.5 + c)) % (2 * math.pi)
			local reach = Scaled(info.reach, look.lowHealthReachAll or 0.5, REACHES.lowHealthBloodReach)
			local front = SWIRL_OUT - (SWIRL_OUT - SWIRL_DEEPEST) * reach * c
			local half = corner * math.max(front / SWIRL_FRONT, 1.02)
			swirl.tex:SetSize(half * 2, half * 2)
			swirl.tex:SetRotation(swirl.angle)
			local r, g, b = Lit(info.color, bright)
			local a = swirlAlpha * info.alpha * math.min(1, c * 2) * fade * (0.9 + 0.2 * heart + 0.3 * flash)
			swirl.tex:SetVertexColor(r, g, b, math.min(1, a))
			swirl.tex:Show()
		else
			swirl.tex:Hide()
		end
	end
	-- The game effect: closing in from past the edges and stronger the weaker
	-- you are, brighter on a beat and in a flash, its layers moving.
	if d.effect then
		local info = shown.effect
		local a = d.effectOn and info and c > 0
			and look.lowHealthBloodAlpha * info.alpha * math.min(1, c * 2) * fade or 0
		if a > 0 then
			local grow = 1 + EFFECT_OUT * (1 - c)
			local pull = ((info.reach or 0.5) - 0.5) * 2 * EFFECT_REACH_MOST
			d.effect:Place(width * grow, height * grow, pull > 0 and pull * c or pull)
			d.effect:Step(spun)
			d.effect:SetAlpha(math.min(1, a * (0.9 + 0.2 * heart + 0.3 * flash)))
			d.effect:Show()
		else
			d.effect:Hide()
		end
	end
	-- The portal: further away (its rim further in) the weaker you are, and stronger.
	-- With secret health: the rest fades by the frame's alpha from the game, and
	-- the model didn't follow it (seen: it stayed at full health, all else faded
	-- out), so it takes the game's number itself, as fully in (its opacity
	-- setting can't scale a secret number); hidden if that fails.
	local portal, info = d.portal, shown.portal
	if portal then
		local a = info and (look.lowHealthPortalAlpha or 0) * (info.alpha or 1) * math.min(1, c * 2) * fade or 0
		local curve = secret and a > 0 and SecretCurve()
		if secret then
			local ok = curve and pcall(SecretAlpha, portal, curve)
			a = ok and 1 or 0
		end
		if a > 0 then
			local out = info.out or PORTAL_OUT
			portal:SetPosition(out + ((info.distance or PORTAL_FULL) - out) * c, 0, 0)
			portal:SetModelScale(info.scale or 1)
			if not secret then portal:SetAlpha(math.min(1, a)) end
			portal:Show()
		else
			portal:Hide()
		end
	end
	d.reach, d.reachSides = size, sides
	return size
end

-- What's wanted now: the share of health to go by (nil: secret), and whether
-- the edges are wanted at all.
-- Whether its Show in row has it on here and now (read four times a second:
-- the rules aren't cheap).
local rowShows, rowReadAt = true, -1
local function RowShows(now)
	if db.lowHealthAlways then
		return true
	end
	if now - rowReadAt >= 0.25 then
		rowReadAt = now
		local ok, shows = pcall(ns.RowOnNow, ROW_KEY, false, true)
		rowShows = ok and shows and true or false
	end
	return rowShows
end

-- The game's own low-health warning: a red flash at the screen's edges, off
-- with its Accessibility tick "Do Not Flash Screen at Low Health" (this CVar).
-- nil: the client has no such setting.
local GAME_FLASH_CVAR = "doNotFlashLowHealthWarning"

-- While Vitals Vision is on (its Health tab and Screen edges), that tick is
-- ticked: ours replaces the game's flash. Yours back when it's off, at
-- logout and on /cine stop (every set let go); untick it yourself in the
-- game's settings meanwhile and yours wins. (Asked for 2026-11-30.)
local FLASH_OFF = ns.CVarSet("Game's low health flash off", "Vitals Vision on: its edges replace the game's red flash",
	{ playerWins = true, values = { [GAME_FLASH_CVAR] = "1" } })
ns.VITALS_GAME_FLASH_OFF = FLASH_OFF

-- Your own tick (true: no flash). While ours is written, yours is the one
-- saved to put back. nil: the client has no such setting.
function ns.GameLowHealthFlashOff()
	local value = GetCVar(GAME_FLASH_CVAR)
	if value == nil then return nil end
	local saved = ns.db and ns.db.savedCVars and ns.db.savedCVars[GAME_FLASH_CVAR]
	if FLASH_OFF.active and saved ~= nil then value = saved end
	return tostring(value) == "1"
end

-- The edges held back by that tick (Follow the game's setting).
local function GameSaysNoFlash()
	return db.lowHealthFollowGame and ns.GameLowHealthFlashOff() == true
end

-- Holds or lets go of the tick above, as Vitals Vision is on or off. (Not
-- after its loop failed, ClearVitals, or while Cinematic is stopped.)
local flashGivenBack = false
-- (Unticked by you while ours held it: yours for the session, not ticked
-- again when Vitals Vision comes back on. Without it, turning its tab or
-- edges off and on, or /cine stop and resume, ticked it over yours again.
-- The release review, 2026-11-30. Until a /reload; the kit test clears it.)
ns.vitalsFlashYours = false
local function HoldGameFlash()
	if not db or ns.GameLowHealthFlashOff() == nil then return end
	if FLASH_OFF.active and not ns.IsCVarHeld(GAME_FLASH_CVAR)
		and not (db.cvarsLeftAlone and db.cvarsLeftAlone[GAME_FLASH_CVAR]) and not ns.vitalsFlashYours then
		ns.vitalsFlashYours = true
		ns.Log("vitals", "game's low health flash: you unticked it, yours for the session")
	end
	local want = not flashGivenBack and not ns.vitalsFlashYours and not (ns.IsSuspended and ns.IsSuspended())
		and ns.Setting(ns.VITALS_HEALTH_TAB) and db.lowHealthEdges and not GameSaysNoFlash() and true or false
	if want ~= (FLASH_OFF.active or false) then
		ns.Log("vitals", "game's low health flash " .. (want and "ticked off (Vitals Vision on)" or "yours back"))
		ns.ApplyCVarSet(FLASH_OFF, want)
	end
end
-- (Logging out: yours back before the game saves it. Named for the test.)
function ns.VitalsFlashLetGo() pcall(ns.ApplyCVarSet, FLASH_OFF, false) end
local flashLetGo = CreateFrame("Frame")
flashLetGo:RegisterEvent("PLAYER_LOGOUT")
flashLetGo:SetScript("OnEvent", function() ns.VitalsFlashLetGo() end)

-- While our edges show, the game's red flash is hidden under them (its
-- alpha: it pulses by setting its own, so that's hooked too). Back as it
-- was once ours are gone. Only its alpha: the game still shows and hides it.
local hideGameFlash, gameFlashHooked = false, false
local function GameFlashHidden(hide)
	local gameFrame = _G.LowHealthFrame
	if not gameFrame or hide == hideGameFlash then return end
	hideGameFlash = hide
	if not gameFlashHooked then
		gameFlashHooked = true
		local setting = false
		hooksecurefunc(gameFrame, "SetAlpha", function(self)
			if hideGameFlash and not setting then
				setting = true
				self:SetAlpha(0)
				setting = false
			end
		end)
	end
	gameFrame:SetAlpha(hide and 0 or 1)
end

-- The test's made-up health, t seconds in.
local function TestShare(t)
	local progress = math.min(1, t / math.max(0.1, test.time))
	if test.hits then -- (in steps, each a hit)
		local steps = math.max(1, math.floor(test.time / TEST_HIT_EVERY))
		progress = math.min(1, math.ceil(progress * steps - 0.001) / steps)
	end
	return test.from + (test.to - test.from) * progress
end
function ns.VitalsTestShare() return test and TestShare(GetTime() - test.start) or nil end -- (the list's demo says it)

local function Wanted(now)
	if test then
		local t = now - test.start
		if t > test.time + (test.hold or TEST_HOLD) then
			local quiet = test.quiet
			test = nil
			if not quiet then ns.Print(L["Vitals Vision test done."]) end
		else
			return TestShare(t), db.lowHealthEdges, true
		end
	end
	if not ns.Setting(ns.VITALS_HEALTH_TAB) or not db.lowHealthEdges or GameSaysNoFlash() or not RowShows(now) then
		return 1, false
	end
	if ns.Flag(UnitIsDeadOrGhost("player")) then
		return 1, false, false, true
	end
	return HealthShare(), true
end

local belowStart = false -- health known to be under Starts (not when secret)

-- The sound at Full, once each time down: above it by this again before the
-- next (nor at login, already under it). A quick look comes down to its own
-- low, so it's heard with Full set under that too.
local SOUND_AGAIN = 0.05
local soundReady = false
local function SoundAtFull(share)
	local _, full = Thresholds()
	if test and test.quiet then full = math.max(full, test.to) end
	if share > full + SOUND_AGAIN then
		soundReady = true
	elseif soundReady and share <= full then
		soundReady = false
		ns.PlayVitalsSound(db.lowHealthSound)
	end
end

-- When your health or a fight last changed (the events below), and how long
-- after that Update keeps running with secret health.
local healthEventAt = 0
local SECRET_STILL = 3
local SECRET_DRAW = 1 / 40 -- (seconds: how often the layers are drawn with secret health, see Update)
local secretAwakeLogAt, secretEvents = nil, {} -- (dev copy's log of why it's awake: Update)
-- (Timed for the Profiler: it runs every frame while your health is secret,
-- WoW Forever all the time, 0.14 ms a frame by /cine debug loops,
-- 2026-11-11. Its parts too, to see which one.)
Apply = ns.Profiled("Vitals: apply", Apply)
Beat = ns.Profiled("Vitals: heartbeat", Beat)
Sparking = ns.Profiled("Vitals: sparks", Sparking)
WantedTheme = ns.Profiled("Vitals: theme", WantedTheme)
Wanted = ns.Profiled("Vitals: health", Wanted)
local function Update(_, elapsed)
	local now = GetTime()
	flashGivenBack = false -- (running again: /cine resume revived it)
	local look = Look()
	theme = WantedTheme(look)
	look = ThemeLook(look, theme)
	if theme ~= screen.shown then
		SyncThemeLook(theme)
		UseTheme(screen, theme, look)
	end
	local share, on, testing, dead = Wanted(now)
	if share and on and not testing then healthGuess = share end
	if on or testing then
		local known = share or healthGuess
		if known then SoundAtFull(known) end
	end
	-- A big hit, or smaller ones adding up to Hits adding up to: a flash (only
	-- by what was shown: a heal doesn't).
	-- (Secret health, in fights on retail: by the hit event's amounts, plain.)
	local lostNow, bigHit = 0, false
	if on and share and lastHealth then
		lostNow = math.max(0, lastHealth - share)
		bigHit = lostNow >= db.lowHealthFlashHit
	elseif on and share == nil then
		lostNow, bigHit = woundLost, woundHit
	end
	woundLost, woundHit = 0, false
	lostAdding = on and lostAdding + lostNow or 0
	local hit = bigHit or lostAdding >= db.lowHealthFlashAdded
	if hit then
		lostAdding = 0
		if look.lowHealthFlash then flash = 1 end
	end
	screen.level = level
	Sparking(screen, look, elapsed, hit)
	lastHealth = share
	belowStart = on and share ~= nil and share < db.lowHealthStart
	flash = Approach(flash, 0, elapsed, look.lowHealthFlashTime or 0.6)
	local secret = on and share == nil
	local target = on and (share and LevelAt(share) or 1) or 0
	if on and not testing and not secret and not ns.Flag(UnitAffectingCombat("player")) then
		target = target * db.lowHealthCalm
	end
	-- (Secret, the level went all the way in and the game's alpha hid it. Out
	-- of it (a fight over, Vitals turned off by a profile): from where it
	-- should be, else the edges showed at full and eased out.)
	if screen.wasSecret and not secret and level > target then
		level, liftSpeed = target, 0
	end
	screen.wasSecret = secret
	if dead or target >= level then
		-- Closing in (or dying): straight there, quickly.
		level = Approach(level, target, elapsed, dead and DEATH_FADE or db.lowHealthFollow)
		liftSpeed = 0
	else
		-- Lifting: speeding up to at most Lift speed, slowing to settle, so a
		-- big heal eases the edges back rather than snapping them out.
		local gap = level - target
		local wanted = math.min(db.lowHealthLiftSpeed, math.sqrt(2 * LIFT_EASE * gap))
		liftSpeed = math.min(wanted, liftSpeed + LIFT_EASE * elapsed)
		level = math.max(target, level - liftSpeed * elapsed)
		if level - target < 0.001 then level = target end
	end
	screen.level, screen.flash = level, flash
	local k, heart = Beat(screen, look, elapsed)
	local fade = 1
	if secret then
		local curve = SecretCurve()
		if curve then
			-- (The game's own number, secret: straight into SetAlpha.)
			pcall(SecretAlpha, frame, curve)
		else
			fade = 0
		end
	else
		frame:SetAlpha(1)
	end
	local shown = (k > 0 or flash > 0) and fade > 0
	frame:SetShown(shown)
	-- (Each time the edges come up, in the log, and why: tracking down a
	-- profile switch that showed them.)
	if shown ~= screen.wasShown then
		screen.wasShown = shown
		GameFlashHidden(shown)
		if shown then
			ns.Log("vitals", ("edges up: %s, on %s, health %s, level %.2f, flash %.2f, profile %s"):format(
				test and (test.quiet and "quick look" or "test") or glimpse and "quick look easing out" or "health",
				tostring(on), secret and "secret" or tostring(share), level, flash, tostring(ns.ActiveProfile())))
		end
	end
	-- (Secret health, in fights on WoW Forever always: it can't tell full from
	-- low, so every layer was drawn every frame under the game's alpha, 0.09 ms
	-- a frame at 113 fps, Tools/perf/ledger.md 2026-11-23. Then drawn 40 times
	-- a second, and at once on a hit, a flash or a test: Apply's motion goes
	-- by GetTime, so it moves as fast, in steps 25 ms apart at most.)
	local drawNow = true
	if shown and secret and not hit and flash == 0 and not test and not glimpse then
		screen.drawWait = (screen.drawWait or 0) + elapsed
		drawNow = screen.drawWait >= SECRET_DRAW
	end
	if shown and drawNow then
		screen.drawWait = 0
		Apply(screen, look, k, fade, heart, secret)
	elseif shown then
		-- (Not drawn this frame: as drawn last.)
	else
		ClearSparks(screen)
	end
	-- Settled with nothing showing (and not secret: that's left running, as
	-- the game's alpha follows your health with no events to go by here).
	if not shown and not secret and not test and level == 0 and flash == 0 then
		glimpse = nil
		driver:Hide()
	end
	-- Secret health (WoW Forever, always): it can't tell full health from low,
	-- so it ran every frame for good, 0.15 ms a frame at full health. Now it
	-- sleeps once your health hasn't changed for SECRET_STILL seconds out of
	-- a fight: the game's alpha it set last still fits the health you have,
	-- and the next change (a hit, a heal, regen, a fight) wakes it. Low and
	-- not regenerating out of a fight, the beat holds still till then.
	local fighting = InCombatLockdown() or ns.Flag(UnitAffectingCombat("player"))
	if secret and not test and not glimpse and not dead and flash == 0 and level == target
		and now - healthEventAt >= SECRET_STILL and not fighting then
		if ns.isDev then ns.Log("vitals", "asleep (secret health, still for " .. SECRET_STILL .. " s)") end
		driver:Hide()
	elseif secret and ns.isDev and now - (secretAwakeLogAt or 0) >= 10 then
		-- (Dev copy: why it's still awake with secret health, every 10 s, and
		-- the events that came meanwhile.)
		secretAwakeLogAt = now
		local why = test and "a test" or glimpse and "a quick look" or dead and "dead" or flash ~= 0 and "a flash"
			or level ~= target and ("level %.3f, target %.3f"):format(level, target)
			or fighting and "a fight" or ("health event %.1f s ago"):format(now - healthEventAt)
		local counts = {}
		for event, count in pairs(secretEvents) do counts[#counts + 1] = event .. " " .. count end
		wipe(secretEvents)
		ns.Log("vitals", "awake (secret health): " .. why .. "; events in 10 s: "
			.. (#counts > 0 and table.concat(counts, ", ") or "none"))
	end
end

-- Something changed (health, combat, a setting): run until settled.
local function Wake()
	if driver then driver:Show() end
end
-- (On but unchanged costs nothing, Tools/inert-plan.md: your health's events
-- (health, most health, hits, a fight's edges) listened to only while the
-- edges can show: the Health tab's page and tab on, Screen edges ticked and
-- its Show in row on somewhere. Kept by ns.SettingsGate (Core.lua), asked
-- again after a settings change; synced as you enter the world (all of them
-- from login till then), on a settings change and from the pages' refresh
-- below. On ns, not locals: this file's main chunk is near Lua's 200.)
ns.vitalsGate = { unitOn = true, UNIT = { "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_COMBAT" },
	FIGHT = { "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" } }
ns.vitalsGate.Live, ns.vitalsGate.LiveAgain = ns.SettingsGate(function()
	return ns.PageSetting(ns.VITALS_HEALTH_TAB) and db.lowHealthEdges
		and (not ns.RowOnAnywhere or ns.RowOnAnywhere(ROW_KEY, db.lowHealthAlways)) and true or false
end)
function ns.vitalsGate.Sync()
	local gate = ns.vitalsGate
	local want = gate.Live()
	if want == gate.unitOn or not gate.frame then return end
	gate.unitOn = want
	for _, event in ipairs(gate.UNIT) do
		if want then gate.frame:RegisterUnitEvent(event, "player") else gate.frame:UnregisterEvent(event) end
	end
	for _, event in ipairs(gate.FIGHT) do
		if want then gate.frame:RegisterEvent(event) else gate.frame:UnregisterEvent(event) end
	end
end
ns.Listen("SETTINGS_CHANGED", function() ns.vitalsGate.Sync() end)
ns.RefreshLowHealth = function()
	ns.vitalsLook.Drop()
	wipe(secretCurves) -- (their points follow the start and full settings)
	if screen then screen.shown = nil end -- (set up again: the look may have changed)
	ns.vitalsGate.LiveAgain()
	ns.vitalsGate.Sync()
	HoldGameFlash()
	Wake()
	if ns.RefreshManaVision then ns.RefreshManaVision() end -- (low mana: the same pages)
	if ns.RefreshBreathVision then ns.RefreshBreathVision() end -- (low breath: the same pages)
end

-- The page's test: health from one share to another over seconds (then a
-- moment there, then back to yours), in the theme picked. Shows with the
-- edges off too.
function ns.TestLowHealth()
	db = db or ns.GetDB()
	ns.Log("vitals", "test from " .. tostring((ns.Stack(3, 1, 0):match(".+") or "?"):gsub("\n", " ")))
	test = { from = db.lowHealthTestFrom, to = db.lowHealthTestTo, time = db.lowHealthTestTime,
		start = GetTime(), hits = db.lowHealthTestHits }
	glimpse = nil
	lastHealth = test.from
	Wake()
end

-- A quick look (the welcome window's Cinema level): the page's test, shorter,
-- with nothing said in chat. Health falls in hits to low, so the theme's art
-- soaks in with its flashes, held for seconds, then back to yours.
local GLIMPSE_FROM, GLIMPSE_TO, GLIMPSE_TIME = 0.7, 0.1, 1.4
-- (from, time: the health it falls from and how long it takes, in place of those.)
function ns.FlashVitals(seconds, from, time)
	db = db or ns.GetDB()
	ns.Log("vitals", "quick look from " .. tostring((ns.Stack(3, 1, 0):match(".+") or "?"):gsub("\n", " ")))
	test ={ from = from or GLIMPSE_FROM, to = GLIMPSE_TO, time = time or GLIMPSE_TIME, start = GetTime(), hits = true,
		hold = seconds or 2, quiet = true }
	glimpse = true
	lastHealth = test.from
	Wake()
end

-- That look cut short (another level picked): gone at once, not eased out,
-- then back to your own health. (Its test done, its edges still easing out
-- are cut too: else they'd show on the next level.)
function ns.StopVitalsFlash()
	ns.StopVitalsSound()
	if not (test and test.quiet) and not (glimpse and not test) then return end
	test, lastHealth, glimpse = nil, nil, nil
	level, flash, liftSpeed = 0, 0, 0
	ClearSparks(screen)
	if frame then frame:Hide() end
	Wake()
end

function ns.StopLowHealthTest()
	test = nil
	ns.StopVitalsSound()
	Wake()
end

-- (Its loop turned off for failing: the edges put away and the game's own
-- red flash given back, the test or quick look stopped and the level reset,
-- so it starts afresh as it's next wanted. Left, they stayed on screen,
-- frozen, till a reload. Audit 2026-11-25.)
local function ClearVitals()
	ns.StopVitalsSound()
	test, lastHealth, glimpse = nil, nil, nil
	level, flash, liftSpeed, lostAdding = 0, 0, 0, 0
	woundLost, woundHit = 0, false
	if screen then
		ClearSparks(screen)
		screen.wasShown, screen.wasSecret, screen.shown = nil, nil, nil
		if screen.portal then screen.portal:Hide() end
	end
	GameFlashHidden(false)
	flashGivenBack = true
	pcall(ns.ApplyCVarSet, FLASH_OFF, false)
	if frame then frame:Hide() end
	if driver then driver:Hide() end
end

-- The page's test's seconds left (nil: none running; not a quick look's).
function ns.LowHealthTestLeft()
	if not test or test.quiet then return end
	local left = test.start + test.time + (test.hold or TEST_HOLD) - GetTime()
	return left > 0 and left or nil
end

-- /cine vital demo <seconds> [classes]: a random spec's theme each few
-- seconds (each once before any again; not Game art's, or the no-talents
-- one), its name in the middle of the screen (with the class and spec it's
-- for, in the class's colour, under it), your health falling to low in hits
-- and held there. With classes: just their specs', in the menu's order,
-- round again at the end. Again (or "off") to stop.
do
	local DEMO_FROM, DEMO_TO = 0.6, 0.1
	local ticker, label, queue, classes
	local ordered, shownCount, total -- ("all": every theme once, in the menu's order, numbered, then stops)
	local whoText -- (by theme key: its classes and specs, coloured, a line each)
	local classThemes -- (by class token: its specs' themes in order)
	local function Build()
		if whoText then return end
		whoText, classThemes = {}, {}
		for _, class in ipairs(ns.LOW_HEALTH_MENU) do
			local name = LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class[1]] or L[class[2]]
			local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class[1]]
			local themes = {}
			for _, spec in ipairs(class[3]) do
				local info = ns.LOW_HEALTH_THEME[spec[2]]
				if info and spec[1] ~= "No talents yet" then
					local line = L[spec[1]] .. " " .. name
					if color then
						line = ("|cff%02x%02x%02x%s|r"):format(color.r * 255, color.g * 255, color.b * 255, line)
					end
					local list = whoText[info.key] or {} -- (one theme can be more than one spec's)
					whoText[info.key] = list
					list[#list + 1] = line
					themes[#themes + 1] = info
				end
			end
			classThemes[class[1]] = themes
		end
	end
	local function Who(info)
		Build()
		return table.concat(whoText[info.key] or {}, ", ")
	end
	-- The class token for a name typed ("paladin", "death knight",
	-- "deathknight", or the game's name for it in your language).
	local function Squash(text)
		return (text:lower():gsub("[%s_]", ""))
	end
	local function ClassToken(typed)
		typed = Squash(typed)
		for _, class in ipairs(ns.LOW_HEALTH_MENU) do
			local localized = LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class[1]]
			if typed == Squash(class[1]) or typed == Squash(class[2]) or typed == Squash(L[class[2]])
				or (localized and typed == Squash(localized)) then
				return class[1]
			end
		end
	end
	local function Label()
		if label then return label end
		local holder = CreateFrame("Frame", nil, UIParent)
		ns.CoverWorld(holder)
		holder:SetFrameStrata("HIGH")
		holder:EnableMouse(false)
		ns.AddOverlay(holder) -- (shown with the UI hidden too)
		label = holder:CreateFontString(nil, "OVERLAY", "GameFont_Gigantic")
		label:SetPoint("CENTER", 0, 120)
		label:SetShadowOffset(2, -2)
		label.who = holder:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
		label.who:SetPoint("TOP", label, "BOTTOM", 0, -8)
		label.who:SetWidth(UIParent:GetWidth() * 0.6)
		label.who:SetShadowOffset(1, -1)
		label.fade = holder:CreateAnimationGroup()
		local fadeIn = label.fade:CreateAnimation("Alpha")
		fadeIn:SetFromAlpha(0)
		fadeIn:SetToAlpha(1)
		fadeIn:SetDuration(0.4)
		label.holder = holder
		return label
	end
	local function Next(seconds)
		if ordered and queue and not queue[1] then -- (all shown: done)
			ns.VitalsDemo({ "off" })
			ns.Print(L["Vitals Vision demo: all %d shown."]:format(total))
			return
		end
		if not (queue and queue[1]) then
			Build()
			queue = {}
			if ordered then
				local seen = {}
				for _, class in ipairs(ns.LOW_HEALTH_MENU) do
					for _, info in ipairs(classThemes[class[1]]) do
						if not seen[info] then
							seen[info] = true
							queue[#queue + 1] = info
						end
					end
				end
				for _, key in ipairs(ns.LOW_HEALTH_MORE) do queue[#queue + 1] = ns.LOW_HEALTH_THEME[key] end
				shownCount, total = 0, #queue
			elseif classes then
				for _, token in ipairs(classes) do
					for _, info in ipairs(classThemes[token]) do queue[#queue + 1] = info end
				end
			else
				local seen = {}
				for _, class in ipairs(ns.LOW_HEALTH_MENU) do
					for _, info in ipairs(classThemes[class[1]]) do
						if not seen[info] then
							seen[info] = true
							table.insert(queue, math.random(#queue + 1), info)
						end
					end
				end
				for _, key in ipairs(ns.LOW_HEALTH_MORE) do
					table.insert(queue, math.random(#queue + 1), ns.LOW_HEALTH_THEME[key])
				end
			end
			if not classes and not ordered and queue[1] == demoTheme and #queue > 1 then -- (not the same twice in a row)
				queue[1], queue[#queue] = queue[#queue], queue[1]
			end
		end
		demoTheme = table.remove(queue, 1)
		local text = Label()
		text:SetText(L[demoTheme.name])
		text.who:SetText(Who(demoTheme))
		if ordered then -- (numbered, with its key, to match a recording to the themes)
			shownCount = shownCount + 1
			text.who:SetText(("%d / %d " .. ns.DOT .. " %s\n%s"):format(shownCount, total, demoTheme.key, Who(demoTheme)))
		end
		text.holder:Show()
		text.fade:Stop()
		text.fade:Play()
		test = { from = DEMO_FROM, to = DEMO_TO, time = math.min(1.5, seconds / 3), start = GetTime(),
			hits = true, hold = seconds + 1, quiet = true }
		lastHealth = test.from
		if screen then screen.shown = nil end
		Wake()
	end
	-- words: what was typed after "demo", split at spaces: a number of
	-- seconds, class names, or "off". (Nothing, while it's running: stop.)
	function ns.VitalsDemo(words)
		db = db or ns.GetDB()
		local seconds, wanted, i = nil, {}, 1
		while words[i] do
			local word = words[i]
			local token = ClassToken(word)
			if not token and words[i + 1] then -- (two words: "death knight")
				token = ClassToken(word .. words[i + 1])
				if token then i = i + 1 end
			end
			if tonumber(word) then
				seconds = tonumber(word)
			elseif word == "all" then
				wanted.all = true
			elseif token then
				wanted[#wanted + 1] = token
			elseif word ~= "off" then
				ns.Print(L["Vitals Vision demo: no class called \"%s\"."]:format(word))
				return
			end
			i = i + 1
		end
		if ticker then
			ticker:Cancel()
			ticker, demoTheme, test = nil, nil, nil
			if label then label.holder:Hide() end
			if screen then screen.shown = nil end
			Wake()
			ns.Print(L["Vitals Vision demo stopped."])
			if not words[1] then return end
		end
		for _, word in ipairs(words) do
			if word == "off" then return end
		end
		classes, queue, ordered = wanted[1] and wanted, nil, wanted.all
		seconds = math.max(1, seconds or 5)
		Next(seconds)
		ticker = C_Timer.NewTicker(seconds, function() Next(seconds) end)
		ns.Print(L["Vitals Vision demo: a new theme every %s seconds (/cine vital demo to stop)."]:format(seconds))
	end
end

-- A small camera shake, as a big hit might give (the dev copy's page has a
-- button to try it; hits don't shake yet). Each step turns the view for
-- SHAKE_STEP seconds at its share of SHAKE_SPEED degrees a second, yaw and
-- pitch; each list adds up to 0, and what frame timing leaves over is
-- turned back at the end, so the view ends where it started. A camera of
-- ours like any other: it waits its turn, and your input stops it.
local SHAKE_STEP = 0.04
local SHAKE_SPEED = { yaw = 40, pitch = 25 }
local SHAKE_YAW = { 1, -1.8, 1.5, -1.1, 0.4 }
local SHAKE_PITCH = { -0.6, 1.1, -0.9, 0.6, -0.2 }
local SHAKE_AXES = {
	yaw = { "MoveViewRightStart", "MoveViewRightStop", "MoveViewLeftStart", "MoveViewLeftStop",
		"cameraYawMoveSpeed", 180 },
	pitch = { "MoveViewUpStart", "MoveViewUpStop", "MoveViewDownStart", "MoveViewDownStop",
		"cameraPitchMoveSpeed", 90 },
}
local shake -- { start, at = { yaw, pitch }: degrees turned so far, going = { yaw, pitch }: speed now }
local shaker = CreateFrame("Frame")
shaker:Hide()

local function ShakeStop(axis)
	local names = SHAKE_AXES[axis]
	ns.CameraCall("shake", names[2])
	ns.CameraCall("shake", names[4])
	shake.going[axis] = 0
end

-- Turn one axis at `speed` degrees a second (signed; 0 stops). False if the
-- view isn't ours.
local function ShakeTurn(axis, speed)
	if speed == shake.going[axis] then return true end
	ShakeStop(axis)
	if speed == 0 then return true end
	local names = SHAKE_AXES[axis]
	local setting = tonumber(GetCVar(names[5])) or names[6]
	local ok = ns.CameraCall("shake", speed > 0 and names[1] or names[3], math.abs(speed) / setting)
	shake.going[axis] = ok and speed or 0
	return ok
end

local function EndShake()
	if not shake then return end
	ShakeStop("yaw")
	ShakeStop("pitch")
	shake = nil
	shaker:Hide()
end

ns.SetOnUpdate(shaker, function(_, elapsed)
	-- (No shake, the frame hidden: the game never runs this then, the offline
	-- checks' every-update sweep does.)
	if not shake then return end
	-- (What the last frame's speeds turned.)
	for axis, speed in pairs(shake.going) do
		shake.at[axis] = shake.at[axis] + speed * elapsed
	end
	local step = math.floor((GetTime() - shake.start) / SHAKE_STEP) + 1
	if step <= #SHAKE_YAW then
		if not (ShakeTurn("yaw", SHAKE_YAW[step] * SHAKE_SPEED.yaw)
			and ShakeTurn("pitch", SHAKE_PITCH[step] * SHAKE_SPEED.pitch)) then
			EndShake()
		end
		return
	end
	-- Turning back what's left over, until it's under a frame's worth.
	local done = true
	for axis, at in pairs(shake.at) do
		local speed = SHAKE_SPEED[axis] * 0.5
		if math.abs(at) > speed * math.max(elapsed, 0.01) then
			done = false
			ShakeTurn(axis, at > 0 and -speed or speed)
		else
			ShakeTurn(axis, 0)
		end
	end
	if done or GetTime() - shake.start > 1 then EndShake() end
end, EndShake) -- (Its loop turned off for failing: the camera's turning stopped, not left spinning. Audit 2026-11-25.)

function ns.ShakeCamera()
	if shake then return end
	shake = { start = GetTime(), at = { yaw = 0, pitch = 0 }, going = { yaw = 0, pitch = 0 } }
	shaker:Show()
end

if ns.RegisterCamera then
	ns.RegisterCamera("shake", function() return shake ~= nil end, EndShake)
end

-- (Events a client may not have: registering those would error.)
local TALENT_EVENTS = { "PLAYER_TALENT_UPDATE", "CHARACTER_POINTS_CHANGED", "ACTIVE_TALENT_GROUP_CHANGED",
	"PLAYER_SPECIALIZATION_CHANGED", "PLAYER_LEVEL_UP", "TRAIT_CONFIG_UPDATED", "TRAIT_CONFIG_LIST_UPDATED" }
local isTalentEvent = {}
for _, event in ipairs(TALENT_EVENTS) do isTalentEvent[event] = true end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(_, event, _, action, _, amount)
	-- (Your health or a fight changing: with secret health, Update runs on
	-- for a while after the last one, then sleeps: see SECRET_STILL.)
	if event ~= "PLAYER_LOGIN" and not isTalentEvent[event] then
		healthEventAt = GetTime()
		if ns.isDev then secretEvents[event] = (secretEvents[event] or 0) + 1 end
	end
	if event == "UNIT_COMBAT" then
		-- A hit while your health is secret (retail fights): the amount still
		-- comes plain, so it's counted by that. (Plain health: Update's.) Heals
		-- too, for the guess at your health the sound at Full goes by.
		if action ~= "WOUND" and action ~= "HEAL" then return end
		if Secret(amount) or type(amount) ~= "number" or HealthShare() then return end
		local max = UnitHealthMax("player")
		if Secret(max) or type(max) ~= "number" or max <= 0 then return end
		if action == "HEAL" then
			if healthGuess then healthGuess = math.min(1, healthGuess + amount / max) end
			if (ns.Setting(ns.VITALS_HEALTH_TAB) and db.lowHealthEdges) or test or glimpse or (screen and screen.wasShown) then
				Wake() -- (as below, Audit 2026-11-25)
			end
			return
		end
		if healthGuess then healthGuess = math.max(0, healthGuess - amount / max) end
		woundLost = woundLost + amount / max
		woundHit = woundHit or amount / max >= db.lowHealthFlashHit
	elseif event == "PLAYER_REGEN_ENABLED" or event == "PLAYER_REGEN_DISABLED" then
		lostAdding = 0 -- (Hits adding up to: again each fight)
	elseif event == "PLAYER_ENTERING_WORLD" then
		-- (Your health's events kept only while the edges can show: above.
		-- Asked afresh: a loading screen's rare, and an answer kept from
		-- before login would be from no settings.)
		ns.vitalsGate.LiveAgain()
		ns.vitalsGate.Sync()
	elseif event == "PLAYER_LOGIN" then
		db = ns.GetDB()
		-- (The dev copy: the theme editor's edits, over the themes.)
		if ns.isDev and CinematicDB and CinematicDB.vitalsThemeEdits then
			for key in pairs(CinematicDB.vitalsThemeEdits) do ThemeEdited(key) end
		end
		Create()
		ns.SetOnUpdate(driver, ns.Profiled("Vitals", Update), ClearVitals)
		-- (Once a second too: CineMode coming on or off, a profile loaded,
		-- with the edges asleep at full health, turns it on or off.)
		C_Timer.NewTicker(1, function() ns.Guard(HoldGameFlash) end)
		-- (Its Health and Mana tabs' right-click: settled at once, as its page's
		-- switch does. Asleep with secret health, the edges stayed. Audit 2026-11-25.)
		if ns.tabSwitchHooks then
			ns.tabSwitchHooks["tabOn:VitalsVision:"] = function() ns.RefreshLowHealth() end
		end
		events:RegisterUnitEvent("UNIT_HEALTH", "player")
		events:RegisterUnitEvent("UNIT_MAXHEALTH", "player")
		events:RegisterUnitEvent("UNIT_COMBAT", "player")
		ns.vitalsGate.frame, ns.vitalsGate.unitOn = events, true -- (synced as you enter the world: above)
		for _, other in ipairs({ "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_DEAD",
			"PLAYER_ALIVE", "PLAYER_UNGHOST", "PLAYER_ENTERING_WORLD" }) do
			events:RegisterEvent(other)
		end
		for _, other in ipairs(TALENT_EVENTS) do
			pcall(events.RegisterEvent, events, other)
		end
	elseif isTalentEvent[event] then
		autoTheme, autoGameTheme = nil, nil -- (picked again)
		autoZeroTries = 0
	end
	-- (Only with the Health tab on (the page and Allow outside CineMode in
	-- it), or a test or quick look: off, every hit ran a whole update for
	-- nothing. Turned off live, ns.RefreshLowHealth wakes it to settle; a test
	-- wakes it itself. Audit 2026-11-25.)
	-- (Audit 2026-11-25: and while its edges are still up, off or not: with
	-- secret health it sleeps with them shown, so turned off by something that
	-- doesn't call ns.RefreshLowHealth they stayed, the game's flash hidden,
	-- till it was wanted again. Settled, wasShown is false: hits rest it again.)
	-- (And Screen edges ticked: off, nothing of the Health tab draws. 2026-12-03,
	-- Tools/inert-plan.md.)
	if event == "PLAYER_LOGIN" or (ns.Setting(ns.VITALS_HEALTH_TAB) and db.lowHealthEdges) or test or glimpse
		or (screen and screen.wasShown) then
		Wake()
	end
end)

-- Is it showing now? (The minimap button's Minimap Glow Helper.) Only once your
-- health is under Starts: secret health can't tell, so it stays dark.
function ns.VitalsVisionActive()
	return db ~= nil and ns.Setting(ns.VITALS_HEALTH_TAB) and db.lowHealthEdges and belowStart and level > 0
end

-- /cine debug vitals: what the edges and the theme's art are doing now (run
-- it in a fight: health can be secret there).
function ns.ReportVitals()
	if not frame then ns.Print("Vitals Vision: not set up yet") return end
	local function Show(value)
		if Secret(value) then return "secret" end
		if type(value) == "number" then return ("%.2f"):format(value) end
		return tostring(value)
	end
	local health, max = UnitHealth("player"), UnitHealthMax("player")
	ns.Print(("Vitals: on %s, edges %s, art opacity %s, combat %s, test %s"):format(Show(db.lowHealth),
		Show(db.lowHealthEdges), Show(db.lowHealthBloodAlpha), Show(ns.Flag(UnitAffectingCombat("player"))),
		Show(test ~= nil)))
	ns.Print(("Game's low health flash: setting %s (yours: no flash %s, ticked by us %s), followed %s, its frame %s, hidden under ours %s"):format(
		Show(GetCVar(GAME_FLASH_CVAR)), Show(ns.GameLowHealthFlashOff()), Show(FLASH_OFF.active or false),
		Show(db.lowHealthFollowGame), _G.LowHealthFrame and "here" or "none", Show(hideGameFlash)))
	ns.Print(("  health %s / %s, share %s, curve %s, level %.2f, art size %.2f screens"):format(Show(health),
		Show(max), Show(HealthShare()), Show(SecretCurve() and true), level, screen.artScale))
	ns.Print(("  theme %s (edge %s), frame shown %s, alpha %s, driver %s"):format(Show(screen.shown and screen.shown.key),
		Show(screen.shown and screen.shown.edge), Show(frame:IsShown()), Show(frame:GetAlpha()), Show(driver:IsShown())))
	ns.Print("  game art: " .. Show(screen.gameArt) .. ", Blizzard art: " .. Show(screen.pick and screen.pick[1]))
	-- (The rising heat: the theme's, the tick, the files loading, the mask's height, each layer.)
	local heatInfo = screen.shown and screen.shown.heat
	ns.Print(("  heat: theme's %s, tick %s, file %s, mask %s, mask height %s"):format(Show(heatInfo and heatInfo.alpha),
		Show(Look().lowHealthHeat), Show(FileLoads(ART .. "Heat")), Show(screen.heatMask and FileLoads(ART .. "HeatMask")),
		Show(screen.heatMask and screen.heatMask:GetHeight())))
	for i, layer in ipairs(screen.heat or {}) do
		local _, _, _, a = layer.tex:GetVertexColor()
		ns.Print(("    layer %d: shown %s, alpha %s, size %s x %s"):format(i, Show(layer.tex:IsShown()), Show(a),
			Show(layer.tex:GetWidth()), Show(layer.tex:GetHeight())))
	end
	for name, tex in pairs({ art = screen.body, glow = screen.glow, wave = screen.ripple, blizzard = screen.theirs }) do
		local r, g, b, a = tex:GetVertexColor()
		local width, height = tex:GetSize()
		ns.Print(("  %s: shown %s, texture %s, size %s x %s, color %s %s %s, alpha %s, %s, greyed %s"):format(name,
			Show(tex:IsShown()), Show(tex:GetTexture()), Show(width), Show(height), Show(r), Show(g), Show(b), Show(a),
			Show(tex:GetBlendMode()), Show(tex.IsDesaturated and tex:IsDesaturated())))
	end
end

-- /cine debug gameart [off]: the game's edge (GAME_EDGE) in place of the
-- theme's art, in its colours, then the page's test. A test to compare by
-- eye; until /reload or off.
function ns.LowHealthGameArt(arg)
	if not frame then ns.Print("Vitals Vision: not set up yet") return end
	gameArtTest = arg ~= "off" or nil
	UseTheme(screen, WantedTheme(), ThemeLook(Look(), WantedTheme()))
	if gameArtTest then
		ns.Print("Vitals Vision: the game's low-health edge in the theme's colors. Testing (off: /cine debug gameart off)")
		ns.TestLowHealth()
	else
		ns.Print("Vitals Vision: the theme's own art again")
	end
	Wake()
end

-- /cine debug gameedge [number|back|blend|off]: steps through the game's
-- full-screen textures (screen effects, by file number: their names don't
-- say what they look like), one at a time over the whole screen, to pick
-- edges for Game art. As light (most are light on black) or, with blend, as
-- paint. Each: its file number, what it looks like, its kind (the tester's
-- menu's groups), the file's name.
local EDGE_SCOUT = {
	{ 131140, "Red soft edge (the game's low health)", "Edges", "lowhealth" },
	{ 131141, "Blue soft edge (loss of control)", "Edges", "outofcontrol" },
	{ 965906, "Burnt parchment edges", "Edges", "penandinkoverlay" },
	{ 965907, "Burnt parchment edges (smaller)", "Edges", "penandinkoverlay_512" },
	{ 985799, "Grey fog", "Smoke and clouds", "outlinemagicscroll" },
	{ 1273707, "White crackling veins (Demon Hunter)", "Lightning", "dh_demonvisionscroll" },
	{ 1305137, "Olive blotchy cells (Demon Hunter)", "Nature and fel", "dh_demonvisionfire" },
	{ 1305138, "Wispy frame, curls at the bottom", "Edge masks", "dh_demonvisionfiremask" },
	{ 1610628, "Dark fade from the top", "Other", "vignette_t" },
	{ 1802909, "Soft frame, thick at the bottom", "Edge masks", "8fx_mask_fullscreen_01" },
	{ 1803988, "Soft frame, thick at the bottom (2)", "Edge masks", "mask_fullscreen_01" },
	{ 1807126, "White below a wavy line", "Other", "mask_fullscreen_01_scroll" },
	{ 2140999, "Embers and ash flakes", "Fire", "fullscreeneffect_blend_2140999" },
	{ 2144748, "Frame open at the top", "Edge masks", "mask_fullscreen_02" },
	{ 2176482, "Dark from one side (BfA menu)", "Edges", "ui_battleforazeroth_vignette01" },
	{ 2199089, "Green water ripples", "Nature and fel", "fullscreeneffect_2199089" },
	{ 2199924, "Grey-blue water ripples", "Water and ice", "fullscreeneffect_blend_2199924" },
	{ 2199926, "Grey ripples", "Water and ice", "fullscreeneffect_blend_2199926" },
	{ 2199927, "Frosty ragged frame", "Edge masks", "fullscreeneffect_blend_2199927" },
	{ 2202396, "Soft rounded frame", "Edge masks", "mask_fullscreen_03" },
	{ 2202483, "Pale blue blurry blobs", "Water and ice", "fullscreeneffect_blend_2202483" },
	{ 2202649, "Bright cyan blobs", "Water and ice", "fullscreeneffect_blend_2202649" },
	{ 2395778, "Amber flame wisps", "Fire", "fullscreeneffect_2395778" },
	{ 2396780, "Gold water ripples", "Water and ice", "fullscreeneffect_blend_2396780" },
	{ 2510375, "White below a wavy line (2)", "Other", "mask_fullscreen_01_scroll_a" },
	{ 2530675, "White below a wavy line (3)", "Other", "mask_fullscreen_01_scroll_a2" },
	{ 2735672, "Mint green water ripples", "Water and ice", "fullscreeneffect_2735672" },
	{ 3185817, "Faint red swirl round an oval (N'Zoth)", "Edges", "8fx_nzothmental_sanity_cameraattach_3185817" },
	{ 3186659, "Red cracked eye, left of the middle (N'Zoth)", "Other", "8fx_nzothmental_sanityheavy_cameraattach_3186659" },
	{ 3509149, "Grey sideways streaks", "Soul (Shadowlands)", "9fx_soul_camera_vignette_3509149" },
	{ 3509152, "Ghostly face", "Soul (Shadowlands)", "9fx_soul_camera_vignette_3509152" },
	{ 3522951, "Blue lightning veins on blue", "Lightning", "fullscreeneffect_blend_3522951" },
	{ 3522953, "Blue lightning veins", "Lightning", "fullscreeneffect_3522953" },
	{ 3522955, "Blue frame open at the top", "Edge masks", "fullscreeneffect_blend_3522955" },
	{ 3535775, "Black round an oval (barrel hole)", "Edges", "8fx_freehold_barrelhole_camera_3535775" },
	{ 3604146, "White from the right, streaky", "Other", "fx_fxtestscreeneffectsk_aura_3604146" },
	{ 3728762, "Grey sideways streaks (2)", "Soul (Shadowlands)", "9fx_soul_camera_vignette_3728762" },
	{ 3728763, "Small blue wisps in the middle", "Soul (Shadowlands)", "9fx_soul_camera_vignette_3728763" },
	{ 3728764, "Grey water ripples", "Water and ice", "9fx_soul_camera_vignette_3728764" },
	{ 3728765, "Upright bright band, streaks to the right", "Soul (Shadowlands)", "9fx_soul_camera_vignette_3728765" },
	{ 3728766, "Ghostly face (2)", "Soul (Shadowlands)", "9fx_soul_camera_vignette_3728766" },
	{ 3749296, "White sideways band", "Other", "fx_fxtestscreeneffectsk_aura_3749296" },
	{ 3846655, "Dark top corners (Shadowlands menu)", "Edges", "ui_shadowlands_vignette01" },
	{ 4237661, "Thin white curves (knotwork-like)", "Lines and shapes", "fullscreeneffect_blend_4237661" },
	{ 4237662, "Gold marble with sparkles", "Holy and gold", "fullscreeneffect_4237662" },
	{ 4325579, "Faint curves (knotwork-like)", "Lines and shapes", "fullscreeneffect_blend_4325579" },
	{ 4383351, "Rays in from the edges", "Edge masks", "fullscreeneffect_blend_4383351" },
	{ 4417751, "Teal wavy lines", "Water and ice", "fullscreeneffect_blend_4417751" },
	{ 4541185, "Grey wavy wisps", "Smoke and clouds", "fullscreeneffect_4541185" },
	{ 4541187, "Soft rounded frame (wide)", "Edge masks", "fullscreeneffect_blend_4541187" },
	{ 4541189, "Grey wavy folds", "Smoke and clouds", "fullscreeneffect_blend_4541189" },
	{ 4630641, "Brown dirt", "Other", "fullscreeneffect_blend_4630641" },
	{ 4741748, "Grey and white blotches", "Smoke and clouds", "fullscreeneffect_4741748" },
	{ 4741750, "Dark blue night sky, faint stars", "Space", "fullscreeneffect_blend_4741750" },
	{ 4741753, "Purple and blue swirl", "Space", "fullscreeneffect_blend_4741753" },
	{ 4876486, "Lava cracks", "Fire", "fullscreeneffect_4876486" },
	{ 5198840, "Green speckles", "Nature and fel", "fullscreeneffect_blend_5198840" },
	{ 5201310, "Orange wavy lines with specks", "Holy and gold", "fullscreeneffect_blend_5201310" },
	{ 5332772, "Starry nebula", "Space", "fullscreeneffect_blend_5332772" },
	{ 5332774, "Teal with white waves", "Water and ice", "fullscreeneffect_blend_5332774" },
	{ 5371262, "Dark grey soft folds", "Other", "fullscreeneffect_blend_5371262" },
	{ 5373358, "Small leaves in rows", "Other", "fx_fxtestscreeneffectsk_aura_5373358" },
	{ 5556140, "Dark grey veil, darker at the bottom", "Other", "7fx_soulengine_soulwrap_camera_vignette_5556140" },
	{ 5636771, "Pale gold wavy stripes", "Holy and gold", "fullscreeneffect_blend_5636771" },
	{ 5636772, "Pale gold wavy stripes (2)", "Holy and gold", "fullscreeneffect_5636772" },
	{ 5680179, "Green with yellow glows", "Nature and fel", "fullscreeneffect_5680179" },
	{ 5726057, "Cobwebs", "Lines and shapes", "fullscreeneffect_5726057" },
	{ 5737247, "White clouds with dark specks", "Smoke and clouds", "fullscreeneffect_blend_5737247" },
	{ 5737249, "Grey with dark dashes", "Other", "fullscreeneffect_5737249" },
	{ 5737251, "Pale pink with dark dashes", "Other", "fullscreeneffect_blend_5737251" },
	{ 5857660, "Dark purple swirl", "Space", "fullscreeneffect_blend_5857660" },
	{ 5857669, "Purple swirl with stars", "Space", "fullscreeneffect_5857669" },
	{ 5857689, "Soft frame, wavy bottom", "Edge masks", "fullscreeneffect_blend_5857689" },
	{ 5948583, "Round darkening (War Within menu)", "Edges", "ui_mainmenu_warwithin_vignette" },
	{ 6214875, "Dark grey wavy streaks", "Water and ice", "fullscreeneffect_blend_6214875" },
	{ 6214876, "Thin lilac waves on dark", "Water and ice", "fullscreeneffect_blend_6214876" },
	{ 6214877, "Streaky frame", "Edge masks", "fullscreeneffect_blend_6214877" },
	{ 6225095, "White petals in clumps", "Other", "fx_fxtestscreeneffectbrennan_aura_6225095" },
	{ 6225363, "Ragged frame", "Edge masks", "fullscreeneffect_blend_6225363" },
	{ 6225364, "Dark green moss", "Nature and fel", "fullscreeneffect_6225364" },
	{ 6225365, "White clouds", "Smoke and clouds", "fullscreeneffect_blend_6225365" },
	{ 6225366, "Thorny green vines", "Nature and fel", "fullscreeneffect_blend_6225366" },
	{ 6385681, "Lime glow from the bottom", "Other", "fx_fxtestscreeneffectsk_aura_6385681" },
	{ 6907568, "Grey clouds, cyan and lilac tints", "Smoke and clouds", "fullscreeneffect_blend_6907568" },
	{ 6907571, "Pale yellow clouds", "Holy and gold", "fullscreeneffect_blend_6907571" },
	{ 6996935, "Grey flowing smoke", "Smoke and clouds", "fullscreeneffect_blend_6996935" },
	{ 6996936, "Blue swirl with stars", "Space", "fullscreeneffect_6996936" },
	{ 7262880, "White fade from the top", "Other", "cameravignette_7262880" },
	{ 7339122, "Blue water ripples, orange patches", "Water and ice", "fullscreeneffect_blend_7339122" },
	{ 7352941, "Soft frame (3)", "Edge masks", "fullscreeneffect_blend_7352941" },
	{ 7550812, "Round darkening, blue and purple (Midnight menu)", "Edges", "ui_mainmenu_midnight_vignette" },
	{ 7713391, "Small upright rectangle (a UI mask)", "Other", "fullscreeneffect_blend_7713391" },
	{ 7713861, "Big centered rectangle (a UI mask)", "Other", "fullscreeneffect_blend_7713861" },
	-- (Added at the end, numbers kept: the layers of the game effects the
	-- More themes use (ScreenEffects.lua) that weren't in it, for the web
	-- demo's art. Named by file, not yet by eye.)
	{ 2159813, "Fire energy chunks, scrolling (Hellfire's overlay)", "Fire", "fireenergychuncksscroll" },
	{ 2189528, "Fire spike pillar (Hellfire's layer)", "Fire", "8fx_wrathion_firespike_pillar_2189528" },
	{ 4529965, "Golden spell light (Radiance's overlay)", "Holy and gold", "drakks_spell_4529965" },
	{ 1862453, "Wispy sand energy (Radiance's layer)", "Smoke and clouds", "smoke_wispyenergy_sand_a" },
	{ 4421664, "Painted clouds, scrolling (Frostbite's overlay)", "Water and ice", "10fx_painted_cloudscroll_03" },
	{ 4272488, "Green flames (Fel flames' overlay)", "Nature and fel", "4272469_4272488" },
	{ 4295956, "Spell wisps (Fel flames' layer)", "Nature and fel", "10fx_spell30_4295956" },
	{ 5689340, "Light feather impact (Spellfire's layer)", "Holy and gold", "12fx_marchonqueldanas_belorenchildofalar_lightfeather_impact_5689340" },
	-- (And those of the effects some class themes have, 2026-11-04.)
	{ 2159762, "Ambient sparks (Ember glow's overlay)", "Fire", "8fx_generic_spark_ambient_grinder_nocollision_4_2159762" },
	{ 2388126, "Wispy blurred magic (Cyan glow's overlay)", "Smoke and clouds", "wispymagic_necroblur_alift" },
	{ 2499977, "Wispy blurred magic (2) (Cyan glow's layer)", "Smoke and clouds", "wispymagic_necroblurb_a" },
}
local scout, scoutAt, scoutBlend = nil, 0, false
function ns.ScoutGameEdges(arg)
	if arg == "off" then
		if scout then scout:Hide() end
		ns.Print("game edges: off")
		return
	end
	if not scout then
		scout = CreateFrame("Frame", nil, UIParent)
		scout:SetAllPoints(UIParent)
		scout:SetFrameStrata("BACKGROUND")
		scout:EnableMouse(false)
		scout.tex = scout:CreateTexture(nil, "ARTWORK")
		scout.tex:SetAllPoints()
	end
	local number = tonumber(arg)
	if arg == "blend" then
		scoutBlend = not scoutBlend
	elseif arg == "back" then
		scoutAt = scoutAt - 1
	elseif number then
		scoutAt = number
	else
		scoutAt = scoutAt + 1
	end
	scoutAt = (scoutAt - 1) % #EDGE_SCOUT + 1
	local entry = EDGE_SCOUT[scoutAt]
	local loaded = FileLoads(entry[1])
	scout.tex:SetTexture(loaded and entry[1] or nil)
	scout.tex:SetBlendMode(scoutBlend and "BLEND" or "ADD")
	scout:Show()
	ns.Print(("game edge %d of %d: %s (%d), %s%s"):format(scoutAt, #EDGE_SCOUT, entry[2], entry[1],
		scoutBlend and "as paint" or "as light", loaded and "" or ", not on this client"))
	ns.Print("  next: /cine debug gameedge; also back, a number, blend (light or paint), off")
end

-- Edge masks among them (white, the edge in their alpha), for the tester's
-- layers: soft frames, ragged ones, open on one side, a starburst.
local EDGE_MASKS = {
	{ 1802909, "Soft frame, thick at the bottom" }, { 1803988, "Soft frame, thick at the bottom (2)" },
	{ 7352941, "Soft frame (3)" },
	{ 2202396, "Soft rounded frame" }, { 4541187, "Soft rounded frame (wide)" },
	{ 1305138, "Wispy frame, curls at the bottom" }, { 2199927, "Frosty ragged frame" }, { 6225363, "Ragged frame" },
	{ 5857689, "Soft frame, wavy bottom" }, { 6214877, "Streaky frame" }, { 2144748, "Frame open at the top" },
	{ 3522955, "Blue frame open at the top" }, { 4383351, "Rays in from the edges" },
}

-- /cine debug texreel [masks] [shots] [seconds] [from] | pause | off: plays
-- the list above as a slideshow to record, each over the whole screen, first
-- on black then on grey (what's dark or see-through in it shows), with its
-- number, file, name and the name it has here, and the time left. masks:
-- only the edge masks; shots: a screenshot of each half. Seconds each
-- (default 6, 4 with shots), from: the list number to start at.
local reel
function ns.TextureReel(arg)
	arg = arg or ""
	if arg == "off" then
		if reel then reel:Hide() end
		ns.Print("texture reel: off")
		return
	end
	if arg == "pause" then
		if reel and reel:IsShown() then
			reel.paused = not reel.paused
			ns.Print("texture reel: " .. (reel.paused and "paused" or "playing"))
		end
		return
	end
	if not reel then
		reel = CreateFrame("Frame", nil, UIParent)
		reel:SetAllPoints(UIParent)
		reel:SetFrameStrata("FULLSCREEN_DIALOG")
		reel:EnableMouse(false)
		reel.back = reel:CreateTexture(nil, "BACKGROUND")
		reel.back:SetAllPoints()
		reel.tex = reel:CreateTexture(nil, "ARTWORK")
		reel.tex:SetAllPoints()
		local box = reel:CreateTexture(nil, "OVERLAY")
		box:SetColorTexture(0, 0, 0, 0.75)
		box:SetPoint("TOPLEFT", 0, 0)
		box:SetPoint("TOPRIGHT", 0, 0)
		box:SetHeight(96)
		reel.lines = {}
		for i, font in ipairs({ "GameFontNormalHuge", "GameFontHighlightLarge", "GameFontHighlightLarge" }) do
			local line = reel:CreateFontString(nil, "OVERLAY")
			line:SetFontObject(font)
			line:SetPoint("TOP", 0, -10 - (i - 1) * 28)
			reel.lines[i] = line
		end
		local barBack = reel:CreateTexture(nil, "OVERLAY")
		barBack:SetColorTexture(0.2, 0.2, 0.2, 0.9)
		barBack:SetPoint("BOTTOMLEFT", box, "BOTTOMLEFT", 0, 0)
		barBack:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", 0, 0)
		barBack:SetHeight(4)
		reel.bar = reel:CreateTexture(nil, "OVERLAY", nil, 1)
		reel.bar:SetColorTexture(1, 0.82, 0, 1)
		reel.bar:SetPoint("TOPLEFT", barBack, "TOPLEFT")
		reel.bar:SetHeight(4)
		reel.barBack = barBack
		ns.SetOnUpdate(reel, function(self, elapsed)
			if not self.paused then self.left = self.left - elapsed end
			local each = self.each
			while self.left <= 0 do
				self.at = self.at + 1
				if self.at > #self.list then
					self:Hide()
					ns.Print("texture reel: done")
					return
				end
				self.left = self.left + each
				self.shown = nil
			end
			local entry = self.list[self.at]
			local onGrey = self.left <= each / 2
			if self.shown ~= entry or self.onGrey ~= onGrey then
				self.shown, self.onGrey, self.snapped = entry, onGrey, false
				local loaded = FileLoads(entry[1])
				self.tex:SetTexture(loaded and entry[1] or nil)
				self.tex:SetBlendMode("BLEND")
				local g = onGrey and 0.5 or 0
				self.back:SetColorTexture(g, g, g, 1)
				local index = self.numbers[self.at]
				self.lines[1]:SetText(("%d of %d   |   file %d   |   %s%s"):format(index, self.total, entry[1],
					entry[4] or "", loaded and "" or "   |cffff6060NOT ON THIS CLIENT|r"))
				self.lines[2]:SetText(("Named here: \"%s\"   (%s)"):format(entry[2], entry[3] or "edge mask"))
			end
			local remaining = (#self.list - self.at) * each + self.left
			self.lines[3]:SetText(("%s   |   next in %.1fs   |   %d:%02d left"):format(onGrey and "on grey" or
				"on black", self.left, math.floor(remaining / 60), math.floor(remaining % 60)))
			self.bar:SetWidth(math.max(1, self.barBack:GetWidth() * (1 - remaining / (#self.list * each))))
			-- (shots: one a little into each half, once the text has drawn)
			local into = (onGrey and each / 2 or each) - self.left
			if self.shots and not self.snapped and into >= math.min(1, each / 4) then
				self.snapped = true
				Screenshot()
			end
		end)
		reel:SetScript("OnHide", function()
			if ActionStatus then ActionStatus:SetAlpha(1) end
		end)
		-- Space skips to the next texture, Backspace goes back one (also
		-- while paused). Other keys go on to the game as usual; in a fight
		-- the keyboard can't be held, so the keys do nothing extra there.
		reel:EnableKeyboard(true)
		reel:SetPropagateKeyboardInput(true)
		reel:SetScript("OnKeyDown", function(self, key)
			if InCombatLockdown() then return end
			local step = (key == "SPACE" and 1) or (key == "BACKSPACE" and -1) or nil
			self:SetPropagateKeyboardInput(not step)
			if not step then return end
			self.at = math.max(self.at + step, 1)
			if self.at > #self.list then
				self:Hide()
				ns.Print("texture reel: done")
				return
			end
			self.left, self.shown = self.each, nil
		end)
	end
	local words = {}
	for word in arg:gmatch("%S+") do words[#words + 1] = word end
	local masksOnly, shots = false, false
	while words[1] == "masks" or words[1] == "shots" do
		if table.remove(words, 1) == "masks" then masksOnly = true else shots = true end
	end
	local each = math.max(tonumber(words[1]) or (shots and 4 or 6), 1)
	local from = math.max(math.floor(tonumber(words[2]) or 1), 1)
	-- The masks by their number in the big list, so one id names each.
	-- (Only the files this client has: the rest would be bright green.)
	local list, numbers, missing = {}, {}, 0
	for i, entry in ipairs(EDGE_SCOUT) do
		local isMask = false
		for _, mask in ipairs(EDGE_MASKS) do
			if mask[1] == entry[1] then isMask = true end
		end
		if (not masksOnly or isMask) and i >= from then
			if FileLoads(entry[1]) then
				list[#list + 1] = entry
				numbers[#list] = i
			else
				missing = missing + 1
			end
		end
	end
	if missing > 0 then ns.Print(("texture reel: %d left out, not on this client"):format(missing)) end
	if #list == 0 then
		ns.Print("texture reel: nothing from " .. from)
		return
	end
	reel.list, reel.numbers, reel.total, reel.each = list, numbers, #EDGE_SCOUT, each
	reel.at, reel.left, reel.shown, reel.paused, reel.shots = 1, each, nil, false, shots
	reel:Show()
	-- (the game's "Screen captured" would land in the next shot)
	if shots and ActionStatus then ActionStatus:SetAlpha(0) end
	local total = #list * each
	ns.Print(("texture reel: %d textures, %ds each (half on black, half on grey), %d:%02d in all%s")
		:format(#list, each, math.floor(total / 60), total % 60,
			shots and (", a screenshot of each half (%d)"):format(#list * 2) or ""))
	ns.Print("  Space: next, Backspace: back. /cine debug texreel pause, or off")
end

-- The Style hub's Vitals Vision page: the theme, our art and Blizzard's, the
-- shadow and the effects, a preview at the top with the edges closing in.
-- When it shows: the Vitals Vision page. Both in the Visions
-- hub under one icon, a folder tab each (VitalsTabs).
local function VitalsTabs(content, title, picked)
	ns.VisionTabs(content, title, "Vitals Vision", "Vitals Style", picked,
		L["At what health the edges close in, and how fast."],
		L["How it looks: the theme, our art and Blizzard's, the shadow and the heartbeat."])
end

-- Folder tabs on a Vitals page, both its tabs' (ns.FolderTabs, made once
-- every section is): the picked one's settings on the panel under them.
-- (section.body: what its tab made, hidden on the others: search still finds
-- it, and picks its tab; section.foot: under its last row, the panel's
-- bottom under it.) width: the page's narrowest. On ns: the main chunk's
-- locals are near Lua's cap.
function ns.VitalsTabbed(kit, content, stack, width)
	local tabbed = { sections = {}, picked = 1, top = CreateFrame("Frame", nil, content) }
	local room = CreateFrame("Frame", nil, content)
	room:SetSize(width, ns.FOLDER_TAB_HEIGHT + 4)
	stack:Add(room, "label")
	tabbed.top:SetSize(1, 1)
	tabbed.top:SetPoint("TOPLEFT", room, "BOTTOMLEFT", -10, 0)
	local function Widgets()
		local set = {}
		for _, object in ipairs({ content:GetChildren() }) do set[object] = true end
		for _, object in ipairs({ content:GetRegions() }) do set[object] = true end
		return set
	end
	-- A section's start: what's added from here to its Finish is its own.
	function tabbed.Begin()
		local section = { body = CreateFrame("Frame", nil, content), before = nil }
		section.body:SetPoint("TOPLEFT", tabbed.top)
		section.body:SetSize(1, 1)
		section.body.searchAlways = true
		local start = CreateFrame("Frame", nil, section.body)
		start:SetSize(1, 1)
		start:SetPoint("TOPLEFT", tabbed.top, "TOPLEFT", 12, -6)
		stack:Continue(start, "header")
		section.before = Widgets()
		return section
	end
	function tabbed.Finish(section)
		for object in pairs(Widgets()) do
			if not section.before[object] then object:SetParent(section.body) end
		end
		section.before = nil
		section.foot = CreateFrame("Frame", nil, section.body)
		section.foot:SetSize(1, 1)
		stack:Add(section.foot, "label")
		tabbed.sections[#tabbed.sections + 1] = section
	end
	-- Shows the picked tab's section, the panel down past it and across the page.
	function tabbed.Layout()
		if not tabbed.panel then return end
		for i, section in ipairs(tabbed.sections) do section.body:SetShown(i == tabbed.picked) end
		tabbed.Show(tabbed.picked)
		local panel, left, right = tabbed.panel, tabbed.top:GetLeft(), content:GetRight()
		panel:ClearAllPoints()
		panel:SetPoint("TOPLEFT", tabbed.top)
		panel:SetPoint("BOTTOMLEFT", tabbed.sections[tabbed.picked].foot, "BOTTOMLEFT", -12, -10)
		panel:SetWidth(left and right and math.max(right - left - 16, width) or width + 140)
		kit.FitContentHeight(content)
	end
	-- The tabs, once every section is made: tabs, one per section in order
	-- ({ name, tip } each: the order's), each a container (ns.TabContainer)
	-- with keys[i] under pageKeys[i]. What follows goes under the panel.
	function tabbed.Tabs(order, tabs, keys, pageKeys)
		local function Pick(i)
			tabbed.picked = i
			tabbed.Layout()
		end
		for i, section in ipairs(order) do
			section.body.openSection = function() Pick(i) end
		end
		tabbed.sections = order
		local panel, tabFrames, show, base = ns.FolderTabs(content, tabs, Pick)
		tabbed.panel, tabbed.Show = panel, show
		for i, section in ipairs(order) do
			ns.TabContainer(tabFrames[i], section.body, keys[i], pageKeys[i])
		end
		base:SetPoint("TOPLEFT", tabbed.top)
		local afterTabs = CreateFrame("Frame", nil, content)
		afterTabs:SetSize(1, 1)
		afterTabs:SetPoint("TOPLEFT", panel, "BOTTOMLEFT", 10, -10)
		stack:Continue(afterTabs, "label")
		tabbed.Layout()
	end
	return tabbed
end

-- The theme and sound pickers' names and menus, both Vitals pages' (Vitals Vision's Theme row, the Style
-- page's first rows). Changed: the page's own, after a pick. Called once a page, as its body is made.
function ns.VitalsPickers(kit, Changed)
	local pick = {}
	local EDITED = " |cff999999(" .. L["edited"] .. ")|r"
	local function ThemeName(key)
		ns.VitalsThemesCurrent()
		local info = ns.LOW_HEALTH_THEME[key]
		return info and L[info.name] .. (info.edited and EDITED or "") or key
	end
	local function AutoText()
		return L["Auto"] .. ": " .. ThemeName(ns.LowHealthAutoTheme())
	end
	local function Choices() -- (flat: the button that steps through them)
		local list = { { value = "auto", text = AutoText() } }
		for _, info in ipairs(ns.LOW_HEALTH_THEMES) do
			list[#list + 1] = { value = info.key, text = ThemeName(info.key) }
		end
		for _, info in ipairs(ns.LOW_HEALTH_MY_THEMES) do
			list[#list + 1] = { value = info.key, text = info.name }
		end
		return list
	end
	-- A class in the menus: its name in its color, marked if only retail has it.
	local RETAIL = " |cff999999(" .. L["retail"] .. ")|r"
	local function ThemeClassName(class)
		local name = LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class[1]] or L[class[2]]
		local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class[1]]
		if color then
			name = ("|cff%02x%02x%02x%s|r"):format(color.r * 255, color.g * 255, color.b * 255, name)
		end
		return name .. (class.retail and RETAIL or "")
	end
	-- A theme a friend shared, pasted in: what it is shown before it's added.
	local function ImportTheme()
		ns.ShowShareImport(L["Import a Vitals theme"], {
			read = ns.ReadSharedVitalsTheme,
			describe = function(info)
				local function Safe(text) return (tostring(text or ""):gsub("|", "||")) end
				local lines = { ("|cffffd100%s|r %s"):format(L["Theme:"], Safe(info.name)),
					L["Started as: %s"]:format(L[info.from.name]) }
				if info.who then lines[3] = L["Shared by: %s"]:format(Safe(info.who)) end
				return table.concat(lines, "\n")
			end,
			add = function(info)
				if not ns.GetDB() then return nil end
				ns.AddVitalsTheme(info)
				Changed()
				kit.Refresh()
				return true
			end,
		})
	end
	function pick.Theme(picker)
		if not picker.SetupMenu then return end
		-- By class: Auto, then a submenu for each class (in its colour), each
		-- spec in it with its theme. (Replaces the flat list the helper made.)
		local function PickTheme(key)
			ns.GetDB().lowHealthTheme = key
			SyncThemeLook(WantedTheme()) -- (its defaults on the page before it shows)
			Changed()
			kit.Refresh()
		end
		local function Picked(key)
			local d = ns.GetDB()
			return d ~= nil and d.lowHealthTheme == key
		end
		picker:SetupMenu(function(_, root)
			root:CreateRadio(AutoText(), function() return Picked("auto") end, function() PickTheme("auto") end)
			ns.MenuDivider(root)
			for _, class in ipairs(ns.LOW_HEALTH_MENU) do
				local menu = root:CreateButton(ThemeClassName(class))
				for _, spec in ipairs(class[3]) do
					local key = spec[2]
					menu:CreateRadio(L[spec[1]] .. ": " .. ThemeName(key) .. (spec.retail and RETAIL or ""),
						function() return Picked(key) end, function() PickTheme(key) end)
				end
			end
			-- Those no class has (swirls, portals...).
			local more = root:CreateButton(L["More themes"])
			for _, key in ipairs(ns.LOW_HEALTH_MORE) do
				more:CreateRadio(ThemeName(key), function() return Picked(key) end, function() PickTheme(key) end)
			end
			-- Theirs, then a new one from the theme shown.
			ns.MenuDivider(root)
			if #ns.LOW_HEALTH_MY_THEMES > 0 then
				local menu = root:CreateButton(L["Your themes"])
				for _, info in ipairs(ns.LOW_HEALTH_MY_THEMES) do
					local key = info.key
					menu:CreateRadio(info.name, function() return Picked(key) end, function() PickTheme(key) end)
				end
			end
			root:CreateButton("|cff9fd0ff+ " .. L["Create theme"] .. "|r", function()
				PickTheme(ns.CreateVitalsTheme())
			end)
			-- (Copy: of the theme shown; none to copy with a Game art one.)
			if ns.VitalsEditedTheme() then
				root:CreateButton("|cff9fd0ff+ " .. L["Copy theme"] .. "|r", function()
					PickTheme(ns.CreateVitalsTheme(true))
				end)
			end
			root:CreateButton("|cff9fd0ff" .. L["Import theme"] .. "|r", ImportTheme)
		end)
	end
	function pick.Sound(picker)
		if not picker.SetupMenu then return end
		local function PickSound(value)
			ns.GetDB().lowHealthSound = value
			ns.PlayVitalsSound(value)
			Changed()
			kit.Refresh() -- (the volume box greys with Off)
		end
		local function Radio(menu, text, value)
			menu:CreateRadio(text, function()
				local d = ns.GetDB()
				return d ~= nil and d.lowHealthSound == value
			end, function() PickSound(value) end)
		end
		picker:SetupMenu(function(_, root)
			local choices = ns.VitalsSoundChoices()
			Radio(root, choices[1].text, "auto")
			Radio(root, choices[2].text, "off")
			ns.MenuDivider(root)
			for _, class in ipairs(ns.LOW_HEALTH_MENU) do
				local menu = root:CreateButton(ThemeClassName(class))
				Radio(menu, L[class.soundName], class.sound)
				for _, spec in ipairs(class[3]) do
					if spec.sound then
						Radio(menu, L[spec[1]] .. ": " .. L[spec.soundName], spec.sound)
					end
				end
			end
		end)
	end
	pick.Choices, pick.ThemeName, pick.AutoText, pick.Import = Choices, ThemeName, AutoText, ImportTheme
	return pick
end

function ns.CreateVitalsStylePanel(kit)
	local canvas, content = kit.CreateScrollPage()
	local title = kit.Label(content, "GameFontNormalLarge", L["Vitals Vision"])
	VitalsTabs(content, title, 2)
	local intro = kit.PageIntro(content, title,
		L["How the low-health screen edges look."])
	local preview
	local function Changed()
		ns.RefreshLowHealth()
		if preview and preview.drawer then preview.drawer.shown = nil end
	end
	local switch = kit.PageSwitch(content, "lowHealthStyle", L["Enable Page"],
		L["Turns this page's look settings on or off."], intro, Changed)
	-- (Everything below is made the first time the page is needed, not at
	-- login: Options.lua's lazyPages, 2026-12-03. Not indented a step more.
	-- /cine debug vitalspage says to open the page first till then.)
	local function MakeBody()
	local stack = kit.Stack(switch, "check")
	local rows = ns.StyleRows(kit, content, stack, Changed, "lowHealthStyle")
	local On = rows.On

	-- The preview: the screen's shape, the scene behind, the edges drawn on
	-- it as on the screen, at low health (or the test's).
	local PREVIEW_W = 480
	local sim = { health = 0.2, last = 0.2, adding = 0, lift = 0 }
	preview = CreateFrame("Frame", nil, content)
	preview:SetSize(PREVIEW_W, 270)
	if preview.SetClipsChildren then preview:SetClipsChildren(true) end
	local stage = CreateFrame("Frame", nil, preview)
	stage:SetAllPoints()
	stage:SetFrameLevel(preview:GetFrameLevel() + 2)
	local caption = kit.Label(preview, "GameFontDisableSmall", L["Preview"])
	caption:SetPoint("TOPLEFT", 6, -5)
	caption.searchSkip = true
	local healthText = kit.Label(preview, "GameFontHighlightSmall", "")
	healthText:SetPoint("TOPRIGHT", -82, -9) -- (left of the Test button)
	healthText.searchSkip = true
	preview.drawer = NewDrawer(stage)
	function preview:Refresh()
		if not self:IsVisible() then return end -- (the kit refreshes every page's controls)
		local width, height = ns.CoverSize()
		self:SetHeight(math.floor(PREVIEW_W * height / math.max(width, 1) + 0.5))
		ns.StyleScene(self)
		self.drawer.shown = nil
	end
	-- As Update does for the screen, at the preview's health.
	ns.SetOnUpdate(preview, function(self, elapsed)
		if not db then return end
		local d, look = self.drawer, Look()
		local wanted = WantedTheme(look)
		look = ThemeLook(look, wanted)
		if wanted ~= d.shown then
			SyncThemeLook(wanted)
			UseTheme(d, wanted, look)
		end
		local share = sim.health
		if sim.test then
			local t = GetTime() - sim.test
			if t > 10 then
				sim.test = nil
			else
				local steps = math.floor(8 / TEST_HIT_EVERY)
				share = 1 - 0.9 * math.min(1, math.ceil(math.min(1, t / 8) * steps - 0.001) / steps)
			end
		end
		local lost = math.max(0, sim.last - share)
		sim.last = share
		sim.adding = sim.adding + lost
		local hit = lost >= db.lowHealthFlashHit or sim.adding >= db.lowHealthFlashAdded
		if hit then
			sim.adding = 0
			if look.lowHealthFlash then d.flash = 1 end
		end
		Sparking(d, look, elapsed, hit)
		d.flash = Approach(d.flash, 0, elapsed, look.lowHealthFlashTime or 0.6)
		local target = LevelAt(share)
		if target >= d.level then
			d.level = Approach(d.level, target, elapsed, db.lowHealthFollow)
			sim.lift = 0
		else
			local wantedSpeed = math.min(db.lowHealthLiftSpeed, math.sqrt(2 * LIFT_EASE * (d.level - target)))
			sim.lift = math.min(wantedSpeed, sim.lift + LIFT_EASE * elapsed)
			d.level = math.max(target, d.level - sim.lift * elapsed)
		end
		local k, heart = Beat(d, look, elapsed)
		Apply(d, look, k, 1, heart, false)
		healthText:SetText(("%s %d%%"):format(L["Health"], math.floor(share * 100 + 0.5)))
	end)
	preview.pageSwitch = false
	stack:Add(preview, "label")
	ns.StylePopout(preview, kit.Tooltip) -- (StylePages.lua)
	kit.AddControl(preview)

	-- Test: the preview's from full health to 10% in hits, and the Vitals
	-- Vision page's on the screen; Stop with the seconds left meanwhile (as
	-- the camera tests').
	local testButton = ns.StylePreviewTest(preview, kit, L["Shows your health falling in the preview and on screen."], function()
			if ns.LowHealthTestLeft() then
				sim.test = nil
				ns.StopLowHealthTest()
			else
				sim.test = GetTime()
				ns.TestLowHealth()
			end
		end)
	local wait = 0
	ns.SetOnUpdate(testButton, function(self, elapsed)
		wait = wait - elapsed
		if wait > 0 then return end
		wait = 0.2
		local left = ns.LowHealthTestLeft()
		self:SetText(left and L["Stop (%d)"]:format(math.ceil(left)) or L["Test"])
	end)

	-- A dropdown picking from a list, or (no dropdowns on this client) a
	-- button stepping through it. key: a setting, or a field ({ get, set }).
	local function Choose(key, Choices, width, tip, test)
		-- (A theme's field can grey others: a spark's kind, its row.)
		local function Picked()
			Changed()
			if type(key) == "table" then kit.Refresh() end
		end
		local picker = kit.Dropdown and kit.Dropdown(content, key, Choices, width, Picked)
		if not picker then
			picker = ns.PanelButton(content)
			picker:SetSize(width, 22)
			picker:SetScript("OnClick", function(self)
				local list, value = Choices(), ns.StyleKeyGet(key)
				for i, choice in ipairs(list) do
					if choice.value == value then
						ns.StyleKeyPut(key, list[i % #list + 1].value)
						break
					end
				end
				Picked()
				self:Refresh()
			end)
			picker.Refresh = function(self)
				local value = ns.StyleKeyGet(key)
				for _, choice in ipairs(Choices()) do
					if choice.value == value then self:SetText(choice.text) end
				end
			end
			kit.AddControl(picker)
		end
		kit.Tooltip(picker, tip)
		kit.GreyUnless(picker, test or On)
		return picker
	end
	-- A row picking from a list: its name, then the dropdown.
	local function Pick(key, labelText, Choices, tip, test, width)
		local name = stack:Add(kit.Label(content, "GameFontHighlight", labelText), "label")
		name:SetSize(150, 30)
		name:SetJustifyV("MIDDLE")
		local picker = Choose(key, Choices, width or 280, tip, test)
		picker:SetPoint("LEFT", name, "LEFT", 160, 0)
		return picker, name
	end

	-- The theme: Auto (and what it picks for you), or any of them, by class
	-- and spec. (Game art's themes: no longer offered, Blizzard art being a
	-- layer of its own; one already picked still works.)
	local pickers = ns.VitalsPickers(kit, Changed)
	local themePicker, themeName = Pick("lowHealthTheme", L["Theme:"], pickers.Choices,
		L["The look of the edges; Auto picks one for your class and spec."])
	-- (Just after its name, not in line with the rows' choices below.)
	themePicker:ClearAllPoints()
	themePicker:SetPoint("LEFT", themeName, "LEFT", themeName:GetStringWidth() + 10, 0)
	pickers.Theme(themePicker)

	-- Beside the theme: Rename and Delete for one of theirs, Reset theme for
	-- their version of ours (each only when it's that); Create theme where
	-- there's no menu to have it.
	StaticPopupDialogs.CINEMATIC_VITALS_RENAME = StaticPopupDialogs.CINEMATIC_VITALS_RENAME
		or ns.NamePopup(L["Rename the theme:"], function(name, key)
			if name == "" then return true end
			ns.RenameVitalsTheme(key, name)
			Changed()
			kit.Refresh()
		end, { initial = function(key)
			local info = ns.LOW_HEALTH_THEME[key]
			return info and info.name or ""
		end })
	StaticPopupDialogs.CINEMATIC_VITALS_DELETE = StaticPopupDialogs.CINEMATIC_VITALS_DELETE or {
		text = L["Delete the theme %s?"], button1 = YES, button2 = NO,
		OnAccept = function(_, key)
			ns.DeleteVitalsTheme(key)
			Changed()
			kit.Refresh()
		end,
		timeout = 0, whileDead = true, hideOnEscape = true,
	}
	StaticPopupDialogs.CINEMATIC_VITALS_RESET = StaticPopupDialogs.CINEMATIC_VITALS_RESET or {
		text = L["Put %s back as it comes?"], button1 = YES, button2 = NO,
		OnAccept = function(_, key)
			ns.ResetVitalsTheme(key)
			Changed()
			kit.Refresh()
		end,
		timeout = 0, whileDead = true, hideOnEscape = true,
	}
	local function Shown() return ns.GetDB() and ns.VitalsEditedTheme() end
	local function ThemeButton(text, tip, after, when, onClick)
		local button = ns.PanelButton(content)
		button:SetText(text)
		local label = button:GetFontString()
		button:SetSize(math.max(70, (label and label:GetStringWidth() or 50) + 20), 22)
		button:SetPoint("LEFT", after, "RIGHT", 6, 0)
		kit.Tooltip(button, tip)
		button:SetScript("OnClick", function()
			local theme = Shown()
			if theme then onClick(theme) end
		end)
		button.Refresh = function(self)
			local theme = Shown()
			self:SetShown(theme and when(theme) and true or false)
			self:SetEnabled(On(ns.GetDB()))
		end
		button.pageSwitch = false
		kit.AddControl(button)
		return button
	end
	local rename = ThemeButton(L["Rename"], L["A new name for this theme of yours."], themePicker,
		function(theme) return theme.mine end, function(theme)
			ns.ShowPopup("CINEMATIC_VITALS_RENAME", nil, nil, theme.key)
		end)
	local delete = ThemeButton(L["Delete"], L["Deletes this theme of yours."], rename,
		function(theme) return theme.mine end,
		function(theme) ns.ShowPopup("CINEMATIC_VITALS_DELETE", theme.name, nil, theme.key) end)
	local reset = ThemeButton(L["Reset"], L["Undoes your changes to this theme."], themePicker, function(theme) return theme.edited end,
		function(theme) ns.ShowPopup("CINEMATIC_VITALS_RESET", L[theme.name], nil, theme.key) end)
	-- Share: the theme shown as a line of text for a friend, after whichever
	-- of those show. (Import is in the theme menu, or beside it without one.)
	local create -- (Create theme, below, without a menu)
	local share = ThemeButton(L["Share"], L["Gives you this theme as text to share."], themePicker, function() return true end, function(theme)
			ns.ShowCameraShare(ns.ExportVitalsTheme(theme),
				L["Share theme: %s"]:format(theme.mine and theme.name or L[theme.name]))
		end)
	local shareRefresh = share.Refresh
	share.Refresh = function(self)
		shareRefresh(self)
		local theme = Shown() -- (as their own Refresh, which may come after)
		local after = theme and (theme.mine and delete or theme.edited and reset or create) or themePicker
		self:ClearAllPoints()
		self:SetPoint("LEFT", after, "RIGHT", 6, 0)
	end
	if not themePicker.SetupMenu then
		local import = ThemeButton(L["Import theme"], L["Adds a theme a friend shared with Share theme."], share,
			function() return true end, pickers.Import)
		-- (Shown with no theme to edit too: a Game art one picked.)
		import.Refresh = function(self)
			self:SetShown(ns.GetDB() ~= nil)
			self:SetEnabled(On(ns.GetDB()))
		end
		local function Made(key)
			SyncThemeLook(WantedTheme())
			Changed()
			kit.Refresh()
			return key
		end
		local made = ThemeButton(L["Create theme"], L["Makes a blank theme of your own."], themePicker,
			function(theme) return not theme.mine and not theme.edited end, function() Made(ns.CreateVitalsTheme()) end)
		create = ThemeButton(L["Copy theme"], L["A theme of your own, made from the one shown."], made,
			function(theme) return not theme.mine and not theme.edited end, function() Made(ns.CreateVitalsTheme(true)) end)
	end

	-- The sound at Full, under the theme and picked the same way: Auto, Off,
	-- then a submenu for each class. Each is heard as it's picked.
	local soundPicker, soundName = Pick("lowHealthSound", L["Sound:"], ns.VitalsSoundChoices,
		L["The sound that plays as your health runs low."])
	soundPicker:ClearAllPoints()
	soundPicker:SetPoint("LEFT", soundName, "LEFT", themeName:GetStringWidth() + 10, 0)
	-- Beside it, how loud. (Only with a sound to be loud.)
	local soundLoudness = rows.Boxes(soundName)
	soundLoudness:ClearAllPoints()
	soundLoudness:SetPoint("LEFT", soundPicker, "RIGHT", 14, 0)
	-- (From 100: a cue never plays below your Ambience volume, CombatSoundRules.lua's StartHeld.)
	soundLoudness:Box(L["Ambient volume"], "lowHealthSoundVolume", 100, 200, 5, "%d", 100,
		L["How loud the sound plays compared to your ambient volume. 100 is your ambient volume, more is louder."],
		function(d) return On(d) and d.lowHealthSound ~= "off" end, "%")
	pickers.Sound(soundPicker)

	-- The theme's own settings (the theme shown, Auto's pick with Auto): fields
	-- of it, not settings (ns.SetVitalsThemeField). Not with a Game art theme.
	local function Themed(d) return On(d) and ns.VitalsEditedTheme() ~= nil end
	local function ThemeValue(name)
		local theme = ns.GetDB() and ns.VitalsEditedTheme()
		return theme and theme[name]
	end
	local function Field(name, default)
		return { noSettingId = true, -- (a theme's value: no one setting for /cine find)
			get = function()
				local value = ThemeValue(name)
				if value == nil then value = default end
				return value
			end,
			set = function(value)
				if value == "none" then value = nil end
				ns.SetVitalsThemeField(name, value)
			end,
		}
	end
	-- (A color's three parts, each a field, for the page's swatches.)
	local function ColorKeys(name)
		local keys = {}
		for i = 1, 3 do
			keys[i] = {
				get = function()
					local color = ThemeValue(name)
					return color and color[i] or 0
				end,
				set = function(value)
					local color = Copy(ThemeValue(name) or { 0, 0, 0 })
					color[i] = value
					ns.SetVitalsThemeField(name, color)
				end,
			}
		end
		return keys
	end

	-- The rest in folder tabs (ns.FolderTabs, made once every section is):
	-- General, Blizzard's art and ours, the picked one's settings on the
	-- panel under them. (section.body: what its tab made, hidden on the others:
	-- search still finds it, and picks its tab; section.foot: under its last
	-- row, the panel's bottom under it.)
	local tabbed = ns.VitalsTabbed(kit, content, stack, PREVIEW_W)

	-- General: under the theme, the master controls: Strength, Reach, Brightness.
	local general = tabbed.Begin()
	local masters = rows.Boxes()
	masters:Box(L["Strength"], "lowHealthStrength", 0, 100, 5, "%d", 100, L["How strong the whole effect is."], nil,
		"%")
	masters:Box(L["Reach"], "lowHealthReachAll", 0, 100, 5, "%d", 100, L["How far in from the edges the whole effect comes."],
		nil, "%")
	masters:Box(L["Brightness"], "lowHealthBrightness", 0, 100, 5, "%d", 100, L["How bright the art's colors are."],
		nil, "%")

	stack:Header(content, L["Both"])
	local reachBoxes = rows.Boxes()
	reachBoxes:Box(L["Shadow reach, top and bottom"], "lowHealthReach", 10, 50, 1, "%d", 100,
		L["How much of the screen's height the dark top and bottom edges cover at full."], nil, "%")
	reachBoxes:Box(L["Sides"], "lowHealthReachSides", 10, 50, 1, "%d", 100,
		L["How much of the screen's width the dark left and right edges cover at full."], nil, "%")
	local shadowBoxes = rows.Boxes()
	shadowBoxes:Box(L["Darkness"], "lowHealthDark", 0, 100, 5, "%d", 100, L["How dark the edges are at full."], nil, "%")
	shadowBoxes:Box(L["Shadow tint"], "lowHealthRed", 0, 100, 5, "%d", 100,
		L["Black at 0%, the theme's color at 100%."], nil, "%")

	rows.Colors(L["Theme colors"], {
		{ L["Shadow"], ColorKeys("shadow"), L["The dark edges' color, at full Shadow tint."] },
		{ L["Flash"], ColorKeys("flash"), L["The color of a big hit's flash, and the color the world fades to."] },
	}, Themed)

	local function Beating(d) return On(d) and d.lowHealthPulse end
	local pulse = rows.Check("lowHealthPulse", L["Heartbeat"],
		L["The edges throb with a heartbeat, quicker as you weaken."])
	rows.Boxes(pulse):Box(L["Throb"], "lowHealthPulseAmount", 0, 60, 5, "%d", 100,
		L["How much further in each beat pushes the edges (some themes throb more or less)."], Beating, "%")
	local bpm = rows.Boxes()
	bpm:Box(L["Beats a minute as they start"], "lowHealthBpmSlow", 30, 120, 5, "%d", 1, nil, Beating)
	bpm:Box(L["At full"], "lowHealthBpmFast", 60, 200, 5, "%d", 1, L["Beats a minute at full"], Beating)
	local function ThemeBeating(d) return Beating(d) and Themed(d) end
	local themeBeat = rows.Boxes()
	themeBeat:Box(L["Theme's speed"], Field("bpm", 1), 30, 200, 5, "%d", 100,
		L["This theme's heartbeat speed, relative to Beats a minute above. A creeping theme beats slower."], ThemeBeating,
		"%")
	themeBeat:Box(L["Theme's throb"], Field("pulse", 1), 0, 300, 10, "%d", 100,
		L["How much this theme throbs, relative to Throb above."], ThemeBeating, "%")
	rows.Check("lowHealthFlash", L["Flash on big hits"],
		L["The edges flash when a big hit lands."])
	local function Flashing(d) return On(d) and d.lowHealthFlash end
	local flashBoxes = rows.Boxes()
	flashBoxes:Box(L["Flash darkness"], "lowHealthFlashDark", 0, 100, 5, "%d", 100,
		L["How much darker the edges get in a flash, on top of Darkness."], Flashing, "%")
	flashBoxes:Box(L["Flash color"], "lowHealthFlashTint", 0, 100, 5, "%d", 100,
		L["How much a flash tints the edges."], Flashing, "%")
	flashBoxes:Box(L["Flash fade"], "lowHealthFlashTime", 0.1, 3, 0.1, "%.1fs", 1,
		L["Seconds a flash takes to fade."], Flashing)
	tabbed.Finish(general)

	-- The art, in two layers: ours, and Blizzard's (the game's own screen
	-- effects) over it, each on its own or both.
	local Ours, Theirs = On, On
	-- (Each shows while its opacity's above 0.) What's each art's own, then
	-- what's both's: how far in they come, the shadow, the heartbeat.
	-- Each art's opacity: a slider (the settings' own), its tick beside it.
	local function Opacity(key, tip, test)
		local slider = stack:Add(kit.Slider(content, key, L["Opacity"], 0, 100, 1, "%d%%", 100, Changed), "slider")
		kit.Tooltip(slider, tip)
		kit.GreyUnless(slider, test)
		return slider
	end
	local function TickBeside(slider, key, label, tip, test)
		local check = kit.Check(content, key, label, tip, function(value)
			ns.GetDB()[key] = value
			Changed()
			kit.Refresh()
		end)
		-- (Inline, the value sits right of the bar: past it.)
		check:SetPoint("LEFT", slider, "RIGHT", slider.rowName and 70 or 30, 0)
		kit.GreyUnless(check, test or On)
		return check
	end
	local ours = tabbed.Begin()
	stack:Header(content, L["Cinematic art assets"])
	Pick(Field("edge", "none"), L["Edge:"], function()
		local list = {}
		for _, name in ipairs(EDGES) do list[#list + 1] = { value = name[1], text = L[name[2]] } end
		local old = ThemeValue("edge") -- (a theme of theirs from before the redraw)
		if OLD_EDGES[old] then list[#list + 1] = { value = old, text = L["%s (old)"]:format(L[old]) } end
		list[#list + 1] = { value = "none", text = L["None"] }
		return list
	end, L["The theme's art that spreads in from the edges."], Themed, 200)
	rows.Colors(L["Colors"], {
		{ L["Art"], ColorKeys("body"), L["The art's color."] },
		{ L["Glow"], ColorKeys("glow"), L["The glow around the art, added as light. This is Glow's only color."] },
	}, Themed)
	rows.Boxes():Box(L["Glow strength"], Field("glowAlpha", 1), 0, 100, 5, "%d", 100,
		L["How strong the glow is compared to the art."], Themed, "%")
	TickBeside(Opacity("lowHealthBloodAlpha", L["The theme's art (blood, smoke, a glow) that spreads in from the edges as they close in."], Ours), "lowHealthSparks", L["Sparks"], L["The theme's sparks (motes, " ..
		"stars, lightning) and the haze drifting over the edges."], Ours)
	-- (Each reach in two: the top and bottom's, as a share of the height, and the sides', of the width.)
	local function Reaches(key, test)
		local down = stack:Add(kit.Slider(content, key, L["Reach, top and bottom"], 0, 100, 5, "%d%%", 100, Changed),
			"slider")
		kit.Tooltip(down, L["How far in it comes from the top and bottom of the screen at full."])
		kit.GreyUnless(down, test)
		local across = stack:Add(kit.Slider(content, key .. "Sides", L["Reach, sides"], 0, 100, 5, "%d%%", 100,
			Changed), "slider")
		kit.Tooltip(across, L["How far in it comes from the left and right sides."])
		kit.GreyUnless(across, test)
	end
	Reaches("lowHealthBloodReach", Ours)

	-- The theme's sparks: up to four, each a kind (None: not there), its
	-- color, how many and how big, and which edge they start from.
	local SPARK_KINDS = {
		motes = { tex = "Mote", kind = "rise", size = { 0.015, 0.03 }, life = { 2, 3.5 }, speed = 0.05, rate = 30,
			hit = { 2, 4 } },
		stars = { tex = "Star", kind = "twinkle", size = { 0.02, 0.04 }, life = { 1, 2 }, rate = 25, hit = { 2, 3 } },
		lightning = { tex = "Bolt2", kind = "flicker", at = "top", size = { 0.22, 0.38 }, life = { 0.3, 0.5 },
			rate = 4, hit = { 1, 1 } },
		gas = { tex = "Gas", kind = "drift", flat = true, size = { 0.35, 0.6 }, life = { 3, 5 }, rate = 45,
			hit = { 3, 4 } },
		spiral = { tex = "Mote", kind = "spiral", size = { 0.015, 0.03 }, life = { 3, 5 }, rate = 30, hit = { 3, 5 } },
		orbit = { tex = "Star", kind = "orbit", size = { 0.02, 0.04 }, life = { 2, 4 }, rate = 20, hit = { 2, 3 } },
	}
	local KIND_OF = { Mote = "motes", Star = "stars", Bolt = "lightning", Bolt2 = "lightning", Gas = "gas" }
	-- (The menu's choice a spark is: spiraling and orbiting by their motion, the rest by their texture.)
	local function KindOf(info)
		return (info.kind == "spiral" or info.kind == "orbit") and info.kind or KIND_OF[info.tex]
	end
	-- (Its normal size: the old bolt's own, for a theme from before the redraw.)
	local OLD_BOLT = { 0.15, 0.25 }
	local function BaseSize(info) return info.tex == "Bolt" and OLD_BOLT or SPARK_KINDS[KindOf(info)].size end
	local function Sparks() return ThemeValue("sparks") or {} end
	local function SetSpark(i, change)
		local sparks = {}
		for _, info in ipairs(Sparks()) do
			if not info.haze then sparks[#sparks + 1] = Copy(info) end
		end
		change(sparks, sparks[i])
		ns.SetVitalsThemeField("sparks", sparks)
	end
	-- (The haze every theme gets isn't one of them.)
	local function Spark(i)
		local n = 0
		for _, info in ipairs(Sparks()) do
			if not info.haze then
				n = n + 1
				if n == i then return info end
			end
		end
	end
	local function SparkCount()
		local n = 0
		for _, info in ipairs(Sparks()) do
			if not info.haze then n = n + 1 end
		end
		return n
	end
	local function SparkField(i, get, set)
		return { noSettingId = true, -- (a theme's sparks: no one setting for /cine find)
			get = function()
				local info = Spark(i)
				return info and get(info)
			end,
			set = function(value) SetSpark(i, function(_, info) if info then set(info, value) end end) end,
		}
	end
	local function Used(i) return function(d) return Themed(d) and Spark(i) ~= nil end end
	local sparksName = stack:Add(kit.Label(content, "GameFontHighlight", L["Theme's sparks"]), "label")
	sparksName.searchLabel = L["Theme's sparks"]
	for i = 1, 4 do
		local row = CreateFrame("Frame", nil, content)
		row:SetSize(PREVIEW_W, 26)
		stack:Add(row, "label")
		local kind = Choose({
			get = function()
				local info = Spark(i)
				return info and KindOf(info) or "none"
			end,
			set = function(value)
				SetSpark(i, function(sparks, info)
					if value == "none" then
						if info then table.remove(sparks, i) end
						return
					end
					local new = Copy(SPARK_KINDS[value])
					local theme = ns.VitalsEditedTheme()
					new.color = info and info.color or Copy(theme.glow or theme.flash or { 1, 1, 1 })
					if info and value ~= "lightning" then new.at = info.at end
					sparks[info and i or #sparks + 1] = new
				end)
			end,
		}, function()
			return { { value = "none", text = L["None"] }, { value = "motes", text = L["Rising motes"] },
				{ value = "stars", text = L["Twinkling stars"] }, { value = "lightning", text = L["Lightning"] },
				{ value = "gas", text = L["Drifting gas"] }, { value = "spiral", text = L["Spiraling motes"] },
				{ value = "orbit", text = L["Orbiting stars"] } }
		end, 140, L["The sparks that float over the edges."], function(d) return Themed(d) and i <= SparkCount() + 1 end)
		kind:SetPoint("LEFT", row, "LEFT", 0, 0)
		-- (The swatch from just past the dropdown: from it, it'd sit on its text.)
		local past = CreateFrame("Frame", nil, row)
		past:SetSize(1, 1)
		past:SetPoint("LEFT", kind, "RIGHT", 0, 0)
		local swatch = rows.Swatch(past, nil, {
			SparkField(i, function(info) return info.color[1] end, function(info, v) info.color[1] = v end),
			SparkField(i, function(info) return info.color[2] end, function(info, v) info.color[2] = v end),
			SparkField(i, function(info) return info.color[3] end, function(info, v) info.color[3] = v end),
		}, L["Their color."], Used(i))
		local boxes = rows.Boxes(swatch)
		boxes:Box(L["Amount"], SparkField(i, function(info) return info.rate or 0 end,
			function(info, v) info.rate = v end), 0, 120, 5, "%d", 1,
			L["How many appear per minute at full strength. A big hit adds a few more."], Used(i))
		boxes:Box(L["Size"], SparkField(i, function(info)
			return info.size[2] / BaseSize(info)[2]
		end, function(info, v)
			local base = BaseSize(info)
			info.size = { base[1] * v, base[2] * v }
		end), 20, 300, 10, "%d", 100, L["How big they are compared to normal."], Used(i), "%")
		local from = Choose(SparkField(i, function(info) return info.at or "any" end, function(info, v)
			info.at = v ~= "any" and v or nil
		end), function()
			return { { value = "any", text = L["Any edge"] }, { value = "top", text = L["Top"] },
				{ value = "bottom", text = L["Bottom"] }, { value = "sides", text = L["Sides"] } }
		end, 100, L["Which edge they start from."], Used(i))
		from:SetPoint("LEFT", boxes, "RIGHT", 4, 0)
	end

	rows.Check("lowHealthHeat", L["Rising heat"], L["Wisps of heat rise from the bottom of the screen as you weaken."], Ours)
	tabbed.Finish(ours)

	-- The swirl: up to two layers, each a kind (None: not there), its color,
	-- how strong, how quickly it turns and how far in it comes.
	local swirlTab = tabbed.Begin()
	stack:Header(content, L["Swirl"])
	Opacity("lowHealthSwirlAlpha", L["A swirl that turns over the screen as you weaken."], On)
	local SWIRL_KINDS = {
		Swirl = { tex = "Swirl", alpha = 0.6, spin = 8, reach = 0.5 },
		Vortex = { tex = "Vortex", alpha = 0.7, spin = 5, reach = 0.6 },
		Ring = { tex = "Ring", alpha = 0.8, spin = 5, reach = 0.5 },
	}
	local function Swirls() return ThemeValue("swirl") or {} end
	local function SetSwirl(i, change)
		local list = Copy(Swirls())
		change(list, list[i])
		ns.SetVitalsThemeField("swirl", list)
	end
	local function SwirlField(i, get, set)
		return { noSettingId = true, -- (a theme's swirl: no one setting for /cine find)
			get = function()
				local info = Swirls()[i]
				return info and get(info)
			end,
			set = function(value) SetSwirl(i, function(_, info) if info then set(info, value) end end) end,
		}
	end
	local function SwirlUsed(i) return function(d) return Themed(d) and Swirls()[i] ~= nil end end
	local swirlName = stack:Add(kit.Label(content, "GameFontHighlight", L["Theme's swirl"]), "label")
	swirlName.searchLabel = L["Theme's swirl"]
	for i = 1, MAX_SWIRLS do
		local row = CreateFrame("Frame", nil, content)
		row:SetSize(PREVIEW_W, 26)
		stack:Add(row, "label")
		local kind = Choose({
			get = function()
				local info = Swirls()[i]
				return info and info.tex or "none"
			end,
			set = function(value)
				SetSwirl(i, function(list, info)
					if value == "none" then
						if info then table.remove(list, i) end
						return
					end
					local new = Copy(SWIRL_KINDS[value])
					local theme = ns.VitalsEditedTheme()
					new.color = info and info.color or Copy(theme.glow or theme.flash or { 1, 1, 1 })
					list[info and i or #list + 1] = new
				end)
			end,
		}, function()
			return { { value = "none", text = L["None"] }, { value = "Swirl", text = L["Spiral arms"] },
				{ value = "Vortex", text = L["Whirlpool clouds"] }, { value = "Ring", text = L["Portal ring"] } }
		end, 140, L["The kind of swirl."], function(d) return Themed(d) and i <= #Swirls() + 1 end)
		kind:SetPoint("LEFT", row, "LEFT", 0, 0)
		-- (The swatch from just past the dropdown, as the sparks' rows have it.)
		local past = CreateFrame("Frame", nil, row)
		past:SetSize(1, 1)
		past:SetPoint("LEFT", kind, "RIGHT", 0, 0)
		local swatch = rows.Swatch(past, nil, {
			SwirlField(i, function(info) return info.color[1] end, function(info, v) info.color[1] = v end),
			SwirlField(i, function(info) return info.color[2] end, function(info, v) info.color[2] = v end),
			SwirlField(i, function(info) return info.color[3] end, function(info, v) info.color[3] = v end),
		}, L["Its color."], SwirlUsed(i))
		local boxes = rows.Boxes(swatch)
		boxes:Box(L["Opacity"], SwirlField(i, function(info) return info.alpha end,
			function(info, v) info.alpha = v end), 0, 100, 5, "%d", 100, L["How strong it is at full."],
			SwirlUsed(i), "%")
		boxes:Box(L["Speed"], SwirlField(i, function(info) return info.spin end,
			function(info, v) info.spin = v end), -30, 30, 1, "%d", 1,
			L["How fast the swirl turns; below 0 turns the other way."], SwirlUsed(i))
		boxes:Box(L["Reach"], SwirlField(i, function(info) return info.reach end,
			function(info, v) info.reach = v end), 0, 100, 5, "%d", 100,
			L["How far in its clear middle closes at full."], SwirlUsed(i), "%")
	end
	-- (The portal: the dev copy's only for now.)
	if ns.isDev then
		local portalName = stack:Add(kit.Label(content, "GameFontHighlight", "Theme's portal (dev copy)"), "label")
		portalName.searchLabel = "Theme's portal"
		-- (Where it sits, to try out: the theme's own portal changed in place, until /reload;
		-- the numbers to write into LowHealthThemes.lua.)
		local function PortalField(name, default)
			return { noSettingId = true, -- (a theme's portal: no one setting for /cine find)
				get = function()
					local theme = ns.GetDB() and ns.VitalsEditedTheme()
					local portal = theme and theme.portal
					return portal and portal[name] or default
				end,
				set = function(value)
					local theme = ns.VitalsEditedTheme()
					if theme and theme.portal then
						theme.portal[name] = value
					end
				end,
			}
		end
		local function HasPortal(d) return Themed(d) and ns.VitalsEditedTheme().portal ~= nil end
		for _, row in ipairs({
			{ "out", PORTAL_OUT, "Start distance", -20, 10, 0.5, "%.1f", "Where it sits as the edges start to close in. A bigger value brings it nearer, so it looks bigger on screen." },
			{ "distance", PORTAL_FULL, "Full distance", -20, 10, 0.5, "%.1f", "Where it sits at full strength. Its rim should frame the screen." },
			{ "scale", 1, "Size", 0.2, 4, 0.1, "%.1f", "The model's size." },
		}) do
			local slider = stack:Add(kit.Slider(content, PortalField(row[1], row[2]), row[3], row[4], row[5], row[6],
				row[7], 1, Changed), "slider")
			kit.Tooltip(slider, row[8] .. " Dev copy: changes the theme until /reload; run the page's Test to see it.")
			kit.GreyUnless(slider, HasPortal)
		end
		Opacity("lowHealthPortalAlpha", "The theme's portal (one of the game's portal models), its swirling rim " ..
			"closing in around the screen as you weaken. Parked: no theme has one now.", On)
	end
	tabbed.Finish(swirlTab)

	local theirs = tabbed.Begin()
	stack:Header(content, L["Blizzard art assets"])
	TickBeside(Opacity("lowHealthGameAlpha", L["The game's own screen effects closing in at the edges."], Theirs), "lowHealthRipple", L["Ripple wave"], L["A wave of the game's art creeps in on each heartbeat."])
	Reaches("lowHealthGameReach", Theirs)
	local function PatternName(file)
		local pattern = ns.LOW_HEALTH_BLIZZ_PATTERN[file]
		return pattern and L[pattern[2]] or tostring(file)
	end
	local patternHead = stack:Add(kit.Label(content, "GameFontHighlight", L["Pattern"]), "label")
	patternHead.searchLabel = L["Pattern"]
	Pick("lowHealthGamePattern", L["Pattern:"], function()
		local pick = db and WantedTheme().theirs -- (the menu's first made before settings load)
		local list = { { value = "auto", text = L["Theme's pick"] .. ": " .. PatternName(pick and pick[1] or ns.LOW_HEALTH_BLIZZ_EDGE) } }
		for _, pattern in ipairs(ns.LOW_HEALTH_BLIZZ_PATTERNS) do
			if FileLoads(pattern[1]) then
				list[#list + 1] = { value = pattern[1], text = L[pattern[2]], texture = pattern[1],
					tint = pattern.own and WHITE or nil }
			end
		end
		return list
	end, L["Which of the game's effects shows."],
		Theirs)
	Pick("lowHealthGameMask", L["Edge:"], function()
		local list = { { value = "auto", text = L["The pattern's own"] }, { value = "none", text = L["None"] } }
		for _, mask in ipairs(ns.LOW_HEALTH_BLIZZ_MASKS) do
			if FileLoads(mask[1]) then list[#list + 1] = { value = mask[1], text = L[mask[2]] } end
		end
		return list
	end, L["What shape cuts the effect to the screen's edges."], Theirs)
	Pick("lowHealthGameColors", L["Colors:"], function()
		return { { value = "auto", text = L["The pattern's own choice"] },
			{ value = "theme", text = L["The theme's color"] }, { value = "own", text = L["Its own colors"] } }
	end, L["Tint the effect to your theme or keep its own colors."], Theirs)
	local secondHead = stack:Add(kit.Label(content, "GameFontHighlight", L["Second pattern"]), "label")
	secondHead.searchLabel = L["Second pattern"]
	Pick("lowHealthGamePattern2", L["Second pattern:"], function()
		local pick = db and WantedTheme().theirs
		local second = pick and pick.second
		local list = { { value = "auto", text = L["Theme's pick"] .. ": " .. (second and PatternName(second) or L["None"]) },
			{ value = "none", text = L["None"] } }
		for _, pattern in ipairs(ns.LOW_HEALTH_BLIZZ_PATTERNS) do
			if FileLoads(pattern[1]) and pattern.mask then
				list[#list + 1] = { value = pattern[1], text = L[pattern[2]], texture = pattern[1],
					tint = pattern.own and WHITE or nil }
			end
		end
		return list
	end, L["A second game effect over the first."], Theirs)
	rows.Check("lowHealthGameDrift", L["Drift"], L["The game's effects slide slowly under their edge."], Theirs)
	tabbed.Finish(theirs)

	-- Game effect, a tab of its own (was under Blizzard's art, 2026-11-04: in
	-- one long list with the still patterns, hard to tell apart): the theme's
	-- effect field, one of the game's own full-screen effects, its layers
	-- moving, over everything, closing in as you weaken (ScreenEffects.lua),
	-- from the best of them. Retail only: Classic hasn't their files, so no
	-- tab there.
	local effectTab
	if ns.isRetail and ns.SCREEN_EFFECT_PICKS then
		effectTab = tabbed.Begin()
		stack:Header(content, L["Game effect"])
		local about = stack:Add(kit.Label(content, "GameFontHighlightSmall", L["One of the game's own full-screen effects, played the way the game plays it: an edge shape " ..
			"with moving layers inside, in its own colors, over everything else. Unlike the still patterns " ..
			"on the Blizzard tab, this is the whole effect. It closes in from past the edges as you weaken, " ..
			"using the art's opacity."]), "label")
		about:SetWidth(PREVIEW_W)
		about:SetJustifyH("LEFT")
		local effectName = stack:Add(kit.Label(content, "GameFontHighlight", L["Theme's game effect"]), "label")
		effectName.searchLabel = L["Theme's game effect"]
		local row = CreateFrame("Frame", nil, content)
		row:SetSize(PREVIEW_W, 26)
		stack:Add(row, "label")
		local function Effect() return ThemeValue("effect") end
		local kind = Choose({
			get = function()
				local effect = Effect()
				return effect and effect.id or "none"
			end,
			set = function(value)
				if value == "none" then
					ns.SetVitalsThemeField("effect", nil)
				else
					local effect = Effect()
					ns.SetVitalsThemeField("effect", { id = value, alpha = effect and effect.alpha or 1,
						reach = effect and effect.reach or 0.5 })
				end
			end,
		}, function()
			local list = { { value = "none", text = L["None"] } }
			for _, pick in ipairs(ns.SCREEN_EFFECT_PICKS) do list[#list + 1] = { value = pick[1], text = L[pick[2]] } end
			return list
		end, 180, L["One of the game's full-screen effects closing in as you weaken."], Themed)
		kind:SetPoint("LEFT", row, "LEFT", 0, 0)
		local past = CreateFrame("Frame", nil, row)
		past:SetSize(1, 1)
		past:SetPoint("LEFT", kind, "RIGHT", 0, 0)
		-- (Each box changes its part of the theme's effect, the rest kept.)
		local function EffectPart(name, default)
			return { noSettingId = true, -- (a theme's effect: no one setting for /cine find)
				get = function()
					local effect = Effect()
					return effect and effect[name] or default
				end,
				set = function(value)
					local effect = Effect()
					if not effect then return end
					local changed = { id = effect.id, alpha = effect.alpha or 1, reach = effect.reach or 0.5 }
					changed[name] = value
					ns.SetVitalsThemeField("effect", changed)
				end,
			}
		end
		local function HasEffect(d) return Themed(d) and Effect() ~= nil end
		local effectBoxes = rows.Boxes(past)
		effectBoxes:Box(L["Opacity"], EffectPart("alpha", 1), 0, 100, 5, "%d", 100,
			L["How strong it is at full, multiplied by the art's opacity."], HasEffect, "%")
		effectBoxes:Box(L["Reach"], EffectPart("reach", 0.5), 0, 100, 5, "%d", 100,
			L["Where its edge sits. 50 is where the game puts it. Higher brings it further in at full (at 100 " ..
			"it's a third of the way to the middle, and the outer part fills in solid). Lower pushes it out " ..
			"past the screen so less of it shows."], HasEffect, "%")
		tabbed.Finish(effectTab)
	end

	-- The tabs, in their order (made in another: Blizzard's art uses ours' helpers).
	-- ("Blizzard" as it is: its L key is the frost spell's name.)
	-- Mana: low mana's look (ManaVision.lua), its own section.
	local manaTab
	if ns.ManaVisionStyleRows then
		manaTab = tabbed.Begin()
		ns.ManaVisionStyleRows(kit, content, stack, rows)
		tabbed.Finish(manaTab)
	end
	-- Breath: low breath's look (BreathVision.lua), its own section.
	local breathTab
	if ns.BreathVisionStyleRows then
		breathTab = tabbed.Begin()
		ns.BreathVisionStyleRows(kit, content, stack, rows)
		tabbed.Finish(breathTab)
	end
	do
		local order = { general, theirs, ours, swirlTab }
		local list = {
			{ L["General"], L["Overall strength, reach and brightness, plus the shadow, the heartbeat and big hits."] },
			{ "Blizzard", L["The game's own screen effects, cut to an edge, over ours."] },
			{ L["Cinematic"], L["The theme's own art and its sparks."] },
			{ L["Swirl"], L["The theme's swirl: up to two layers turning over the screen."] },
		}
		-- (Each tab a container over its part, its layer off with it: ns.VITALS_TABS.)
		local T = ns.VITALS_TABS
		local keys = { T.general, T.blizzard, T.cinematic, T.swirl }
		local masters = { "lowHealth", "lowHealth", "lowHealth", "lowHealth" }
		if effectTab then
			order[#order + 1] = effectTab
			list[#list + 1] = { L["Game effect"], L["One of the game's own full-screen effects, moving, over all the rest."] }
			keys[#keys + 1], masters[#masters + 1] = T.effect, "lowHealth"
		end
		if manaTab then
			order[#order + 1] = manaTab
			list[#list + 1] = { L["Mana"], L["How the screen looks as your mana runs out."] }
			keys[#keys + 1], masters[#masters + 1] = T.mana, ns.VITALS_MANA_TAB -- (off with the Vision page's Mana)
		end
		if breathTab then
			order[#order + 1] = breathTab
			list[#list + 1] = { L["Breath"], L["How the screen looks as your breath runs out under water."] }
			keys[#keys + 1], masters[#masters + 1] = T.breath, ns.VITALS_BREATH_TAB -- (off with the Vision page's Breath)
		end
		tabbed.Tabs(order, list, keys, masters)
	end

	-- (/cine debug vitalspage: the lowest shown widgets on this page and how
	-- far down, to find what stretches its scroll: it scrolled far past the
	-- last row, 2026-11-04.)
	function ns.VitalsPageDepth()
		local top = content:GetTop()
		if not top then ns.Print("Vitals Style page: not laid out yet (open it first)") return end
		local found = {}
		local function Consider(object, path)
			if object.IsShown and object:IsShown() and object.GetBottom and object:GetBottom() then
				found[#found + 1] = { top - object:GetBottom(), path, object }
			end
		end
		for _, child in ipairs({ content:GetChildren() }) do
			local name = child:GetName() or child:GetObjectType()
			Consider(child, name)
			if child:IsShown() then
				for _, grand in ipairs({ child:GetChildren() }) do
					Consider(grand, name .. " > " .. (grand:GetName() or grand:GetObjectType()))
				end
				for _, region in ipairs({ child:GetRegions() }) do
					local text = region.GetText and region:GetText()
					Consider(region, name .. " > " .. region:GetObjectType() .. (text and (" '" .. ns.Utf8Cut(tostring(text), 30) .. "'") or ""))
				end
			end
		end
		for _, region in ipairs({ content:GetRegions() }) do
			local text = region.GetText and region:GetText()
			Consider(region, region:GetObjectType() .. (text and (" '" .. ns.Utf8Cut(tostring(text), 30) .. "'") or ""))
		end
		table.sort(found, function(a, b) return a[1] > b[1] end)
		ns.Print(("Vitals Style page: %d shown, content height %.0f; the lowest:"):format(#found, content:GetHeight()))
		for i = 1, math.min(8, #found) do
			local f = found[i]
			local w, h = f[3]:GetSize()
			ns.Print(("  %.0f down: %s (%.0f x %.0f)"):format(f[1], f[2], w or 0, h or 0))
		end
	end


	canvas:SetScript("OnShow", kit.PageShown(function()
		kit.Refresh()
		tabbed.Layout() -- (across the page, now it's sized)
	end, content))
	end
	ns.LazyPageBody(canvas, "Vitals Style", MakeBody)
	canvas:Hide()
	kit.RegisterSubpage(canvas, "Vitals Style", L["Vitals Vision"])
end

-- The Vitals Vision page (in the Visions hub), as Tools/vitals-vision-menu-mock.html draws it: a live
-- picture, one card of four rows (Theme, Health, Mana, Breath; one open at a time), + More.
-- The picture is drawn by the screen's own code (NewDrawer and Apply, ns.ManaVisionParts, ns.BreathVisionParts)
-- at low health, or at low mana or breath with that row open: once as anything on the page changes, each
-- frame only while its eye plays a fall. (Its locals its own: this file's main chunk is near Lua's 200.)
function ns.CreateVitalsVisionPanel(kit)
	local canvas, content = kit.CreateScrollPage()
	local title = kit.Label(content, "GameFontNormalLarge", L["Vitals Vision"])
	title:SetPoint("TOPLEFT", 16, -16)
	local spot = CreateFrame("Frame", nil, content)
	spot:SetSize(1, 18)
	spot:SetPoint("LEFT", title, "RIGHT", 1, 0)
	content.pageHelp, content.pageTitle = spot, title
	local function Changed()
		ns.RefreshLowHealth()
		if ns.RefreshManaVision then ns.RefreshManaVision() end
		if ns.RefreshBreathVision then ns.RefreshBreathVision() end
	end
	local switch = kit.PageSwitch(content, "lowHealth", L["Enable Page"],
		L["Turns Vitals Vision on or off."], title, Changed)
	-- (Everything below is made the first time the page is needed, not at
	-- login: Options.lua's lazyPages, 2026-12-03. Not indented a step more.)
	local function MakeBody()
	local stack = kit.Stack(switch, "check")
	local CARD_W, CARD_H, ROW_H = 560, 190, 36
	local LC = ns.LOOK_C or { RAISED = { 0.11, 0.11, 0.12 }, EDGE = { 0.24, 0.24, 0.26, 0.8 } }
	local MANA, BREATH = ns.VITALS_MANA_TAB, ns.VITALS_BREATH_TAB
	local function Card(height, fill, edge, corner)
		local card = CreateFrame("Frame", nil, content)
		card:SetSize(CARD_W, height)
		if ns.RoundBox then ns.RoundBox(card, fill or LC.RAISED, edge or LC.EDGE, corner or 10) end
		return card
	end
	local function DB() return ns.GetDB() end
	local function PageOn() return ns.PageSetting("lowHealth") and true or false end
	local function HealthOn() return DB().lowHealthEdges and DB()[ns.VITALS_HEALTH_TAB] ~= false end
	-- (A look's setting: its Style page's, read only while that page and its tab there are on.)
	local function LookOn(key) return PageOn() and ns.StyleOn("lowHealthStyle") and not ns.MasterOff(key) end

	-- The picture.
	local picture = Card(CARD_H, { 0.085, 0.1, 0.115 }, { 1, 1, 1, 0.07 }, 14)
	stack:Add(picture, "label", 2)
	if picture.SetClipsChildren then picture:SetClipsChildren(true) end
	local fx = CreateFrame("Frame", nil, picture)
	fx:SetAllPoints()
	local scene = fx:CreateTexture(nil, "BACKGROUND", nil, -8)
	scene:SetAllPoints()
	ns.PreviewScene(scene, "crypt", CARD_W / CARD_H)
	local function Layer()
		local layer = CreateFrame("Frame", nil, fx)
		layer:SetAllPoints()
		return layer
	end
	local health = NewDrawer(Layer())
	local mana = ns.ManaVisionParts and ns.ManaVisionParts.New(Layer())
	local breath = ns.BreathVisionParts and ns.BreathVisionParts.New(Layer())
	if mana then mana.frame:Hide() end
	if breath then breath.frame:Hide() end
	-- (Everything cut to the card's rounded shape.)
	if fx.CreateMaskTexture then
		local shape = fx:CreateMaskTexture()
		shape:SetAllPoints(fx)
		shape:SetTexture(ns.TEXTURES .. "PortalCard", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		local function Cut(frame)
			for _, region in ipairs({ frame:GetRegions() }) do
				if region:GetObjectType() == "Texture" then region:AddMaskTexture(shape) end
			end
			for _, child in ipairs({ frame:GetChildren() }) do Cut(child) end
		end
		Cut(fx)
	end
	-- Its bar: which vital, and how low.
	local bar = CreateFrame("StatusBar", nil, picture)
	bar:SetSize(150, 6)
	bar:SetPoint("BOTTOMLEFT", picture, "BOTTOMLEFT", 18, 16)
	bar:SetFrameLevel(fx:GetFrameLevel() + 30)
	bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
	bar:SetMinMaxValues(0, 1)
	local back = bar:CreateTexture(nil, "BACKGROUND")
	back:SetPoint("TOPLEFT", -1, 1)
	back:SetPoint("BOTTOMRIGHT", 1, -1)
	back:SetColorTexture(0, 0, 0, 0.7)
	local barText = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	barText:SetPoint("BOTTOMLEFT", bar, "TOPLEFT", 0, 5)
	barText.searchSkip = true
	local BARS = {
		health = { L["Health"], 0.82, 0.23, 0.16 }, mana = { L["Mana"], 0.25, 0.5, 0.88 },
		breath = { L["Breath"], 0.37, 0.72, 0.85 },
	}

	local open, moreOpen, openMore -- (the open row, + More, and its open row)
	local REST = { health = 0.2, mana = 0.1, breath = 0.2 } -- (how low the still picture is)
	local FALL, HOLD = 8, 2 -- (the eye's fall, then a moment there)
	local playing -- { at, last, adding }
	local function Mode() return (open == "mana" or open == "breath") and open or "health" end
	-- (The still picture's sparks: a few of each kind, always in the same places, or a dragged slider had
	-- them jumping about.)
	local function StillSparks(look)
		local list = look.lowHealthSparks and health.shown and health.shown.sparks
		if not list then return end
		local now = GetTime()
		for _, info in ipairs(list) do
			for _ = 1, info.kind == "drift" and 3 or 4 do Spark(health, info) end
		end
		for i, spark in ipairs(health.sparks) do
			if spark.born then
				local along, deep = 0.08 + 0.84 * (i * 0.618 % 1), 0.06 + 0.1 * (i * 0.382 % 1)
				local at = spark.info.at
				local side = at == "top" and 1 or at == "bottom" and 2 or at == "sides" and 3 + i % 2 or 1 + i % 4
				spark.x = side <= 2 and along or side == 3 and deep or 1 - deep
				spark.y = side == 1 and deep or side == 2 and 1 - deep or along
				spark.life, spark.phase = spark.info.life[2], i
				spark.size = (spark.info.size[1] + spark.info.size[2]) / 2
				spark.born = now - spark.life * 0.4
			end
		end
	end
	local function PaintHealth(share, elapsed)
		local d, look = health, Look()
		local wanted = WantedTheme(look)
		look = ThemeLook(look, wanted)
		if not wanted then return end
		if wanted ~= d.shown then
			SyncThemeLook(wanted)
			UseTheme(d, wanted, look)
		end
		local target = HealthOn() and LevelAt(share) or 0
		if playing then
			-- (A hit, as Update finds one.)
			local lost = math.max(0, playing.last - share)
			playing.last, playing.adding = share, playing.adding + lost
			local hit = target > 0 and lost > 0 and (lost >= db.lowHealthFlashHit or playing.adding >= db.lowHealthFlashAdded)
			if hit then
				playing.adding = 0
				if look.lowHealthFlash then d.flash = 1 end
			end
			Sparking(d, look, elapsed, hit)
			d.flash = Approach(d.flash, 0, elapsed, look.lowHealthFlashTime or 0.6)
			d.level = Approach(d.level, target, elapsed, db.lowHealthFollow)
		else
			ClearSparks(d)
			d.level, d.flash, d.beat = target, 0, 0.5 -- (between two beats)
			StillSparks(look)
		end
		local k, heart = Beat(d, look, elapsed)
		local shown = k > 0 or d.flash > 0
		d.frame:SetShown(shown)
		if not shown then return end
		Apply(d, look, k, 1, heart, false)
		-- (The grade, on the scene itself: a multiplying layer can't be cut to the card's rounded corners.)
		if d.grade:IsShown() then
			scene:SetVertexColor(d.grade:GetVertexColor())
			d.grade:Hide()
		end
	end
	local function Paint(elapsed)
		local mode = Mode()
		local share = REST[mode]
		if playing then
			local t = math.min(1, (GetTime() - playing.at) / FALL)
			-- (Health in eight hits, mana and breath steadily.)
			share = mode == "health" and 1 - 0.9 * math.max(0, math.ceil(t * 8 - 0.001)) / 8 or 1 - 0.95 * t
		end
		local on = PageOn()
		local look = BARS[mode]
		bar:SetValue(share)
		bar:SetStatusBarColor(look[2], look[3], look[4])
		barText:SetFormattedText("%s %d%%", look[1], share * 100 + 0.5)
		scene:SetVertexColor(1, 1, 1)
		health.frame:Hide()
		if mana then mana.frame:Hide() end
		if breath then breath.frame:Hide() end
		if not on then return end
		if mode == "health" then
			PaintHealth(share, elapsed)
		elseif mode == "mana" and mana and DB()[MANA] then
			ns.ManaVisionParts.Paint(mana, false, CARD_W, CARD_H)
			mana.frame:SetAlpha(ns.ManaVisionLevelAt(share))
			mana.frame:Show()
		elseif mode == "breath" and breath and DB()[BREATH] then
			ns.BreathVisionParts.Paint(breath, false, CARD_W, CARD_H)
			ns.BreathVisionParts.Draw(breath, share, true, elapsed)
		end
	end
	local function PaintStill()
		if playing or not picture:IsVisible() then return end
		health.shown = nil -- (set up again: a theme's own field may have changed)
		Paint(0)
	end
	local player = CreateFrame("Frame", nil, picture) -- (its loop: only while the eye plays)
	player:Hide()
	local function StopPlaying()
		if not playing then return end
		playing = nil
		player:Hide()
		PaintStill()
	end
	ns.SetOnUpdate(player, function(_, elapsed)
		if not playing or GetTime() - playing.at > FALL + HOLD then return StopPlaying() end
		Paint(elapsed)
	end, function() -- (failing: turned off, the picture left still)
		playing = nil
		player:Hide()
	end)
	local eye
	do
		local name, line = L["Vitals Vision"], L["Plays a fall in the picture."]
		ns.DemoNames.vitals_picture = { name, line }
		ns.ShowMeAdd("vitals_picture", {
			seconds = FALL + HOLD + 0.2,
			start = function()
				ClearSparks(health)
				health.level, health.flash = 0, 0
				playing = { at = GetTime(), last = 1, adding = 0 }
				player:Show()
			end,
			running = function() return playing ~= nil end,
			stop = StopPlaying })
		eye = ns.MakeDemoEye and ns.ShowMeAvailable("vitals_picture")
			and ns.MakeDemoEye(picture, "vitals_picture", { size = 22 }) or nil
		if eye then
			eye:SetTip(name, line)
			eye:SetPoint("TOPRIGHT", picture, "TOPRIGHT", -14, -12)
			eye:SetFrameLevel(fx:GetFrameLevel() + 30)
		end
	end

	-- The rows' pieces.
	local controls = {} -- (setting -> its control: the kit test's)
	local Relayout, Values
	local function Touched()
		Changed()
		Values()
		PaintStill()
	end
	local function Line(row, from)
		local line = row:CreateTexture(nil, "ARTWORK")
		line:SetColorTexture(1, 1, 1, 0.07)
		line:SetHeight(1)
		line:SetPoint("TOPLEFT", from, 0)
		line:SetPoint("TOPRIGHT", -10, 0)
		return line
	end
	local IN, AT = 28, 230 -- (a row's own settings: their names in from the rows', their controls)
	local function DetailRow(sub, n, label)
		local row = CreateFrame("Frame", nil, sub)
		row:SetPoint("TOPLEFT", sub, "TOPLEFT", 4, -(4 + (n - 1) * ROW_H))
		row:SetPoint("TOPRIGHT", sub, "TOPRIGHT", -4, -(4 + (n - 1) * ROW_H))
		row:SetHeight(ROW_H)
		local text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		text:SetPoint("LEFT", IN, 0)
		text:SetText(label)
		text.searchSkip = true
		Line(row, IN)
		return row
	end
	-- how: { get, set } for a switch that's more than its setting; test: whether it works now.
	local function Switch(row, key, label, tip, test, how)
		local sw = CreateFrame("Button", nil, row)
		ns.MakeSwitchLook(sw, 36, 18)
		sw:SetPoint("RIGHT", row, "RIGHT", -36, 0)
		sw:SetFrameLevel(row:GetFrameLevel() + 2)
		sw.settingKey, sw.searchLabel = key, label
		local function On() if how then return how.get() and true or false end return DB()[key] and true or false end
		function sw:Refresh() ns.PaintSwitchLook(self, On(), not (test or PageOn)()) end
		sw:SetScript("OnClick", function()
			if test and not test() then return end
			local value = not On()
			if how then how.set(value) else DB()[key] = value end
			Changed()
			kit.Refresh()
		end)
		kit.AddControl(sw)
		kit.RecordKey(content, key)
		kit.Tooltip(sw, tip)
		controls[key] = sw
	end
	local function SliderIn(sub, n, key, label, minV, maxV, step, fmt, scale, tip, test, after)
		local row = DetailRow(sub, n, label)
		local slider = kit.Slider(content, key, "", minV, maxV, step, fmt, scale, function()
			if after then after() end
			Touched()
		end)
		slider.valueOnly = true
		slider.searchLabel = label
		slider:SetParent(row)
		slider:SetWidth(200)
		slider:SetPoint("LEFT", row, "LEFT", AT, 0)
		slider.title:ClearAllPoints()
		slider.title:SetPoint("LEFT", slider, "RIGHT", 12, 0)
		slider:SetFrameLevel(row:GetFrameLevel() + 2)
		kit.Tooltip(slider, tip)
		kit.GreyUnless(slider, test)
		controls[key] = slider
	end
	local function PickIn(sub, n, key, label, choices, tip, test)
		local row = DetailRow(sub, n, label)
		local picker = kit.Dropdown(content, key, choices, 230, Touched)
		if not picker then return end
		picker:SetParent(row)
		picker:SetPoint("LEFT", row, "LEFT", AT, 0)
		picker:SetFrameLevel(row:GetFrameLevel() + 2)
		kit.Tooltip(picker, tip)
		kit.GreyUnless(picker, test)
		controls[key] = picker
		return picker
	end
	-- Starts and Full: how low each begins and is all the way in, Full kept 5% under Starts.
	local function Range(sub, start, full, startTip, fullTip, test)
		local function Keep()
			local most = math.max(0, math.floor((DB()[start] - 0.05) * 100 + 0.5) / 100)
			if DB()[full] > most then
				DB()[full] = most
				for _, key in ipairs({ start, full }) do controls[key]:Refresh() end
			end
		end
		SliderIn(sub, 1, start, L["Starts"], 10, 100, 5, "%d%%", 100, startTip, test, Keep)
		SliderIn(sub, 2, full, L["Full"], 0, 90, 5, "%d%%", 100, fullTip, test, Keep)
	end
	-- A card's rows: a click opens a row's own settings under it, or closes them; one open at a time.
	-- Opened(id): tells the page which.
	local function Rows(card, Now, Opened)
		local rows = {}
		function rows.Add(id, label)
			local row = CreateFrame("Button", nil, card)
			row:SetSize(CARD_W - 8, ROW_H)
			row.opened = row:CreateTexture(nil, "BACKGROUND")
			row.opened:SetAllPoints()
			row.opened:SetColorTexture(1, 0.82, 0, 0.07)
			row.over = row:CreateTexture(nil, "BACKGROUND")
			row.over:SetAllPoints()
			row.over:SetColorTexture(1, 1, 1, 0.04)
			row.over:Hide()
			Line(row, 10):SetShown(#rows > 0)
			row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
			row.text:SetPoint("LEFT", 12, 0)
			row.text:SetText(label)
			row.text.searchSkip = true
			row.chev = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
			row.chev:SetPoint("RIGHT", -14, 0)
			row.chev.searchSkip = true
			row.value = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
			row.value:SetPoint("LEFT", row.text, "RIGHT", 16, 0)
			row.value:SetPoint("RIGHT", row, "RIGHT", -36, 0)
			row.value:SetJustifyH("RIGHT")
			row.value:SetWordWrap(false)
			row.value.searchSkip = true
			row:SetScript("OnClick", function()
				if row.Go then return row.Go() end
				if row.sub then Opened(Now() ~= id and id or nil) end
			end)
			row:SetScript("OnEnter", function() row.over:SetShown(row.sub ~= nil or row.Go ~= nil) end)
			row:SetScript("OnLeave", function() row.over:Hide() end)
			row.id = id
			rows[#rows + 1], rows[id] = row, row
			return row
		end
		-- (A match of the page search in it opens it: searchAlways and openSection, Options.lua's ShowMatch.)
		function rows.Sub(row, count, height)
			local sub = CreateFrame("Frame", nil, card)
			sub:SetSize(CARD_W, height or count * ROW_H + 8)
			sub:Hide()
			sub.searchAlways = true
			sub.openSection = function() Opened(row.id) end
			row.sub = sub
			return sub
		end
		function rows.Layout()
			local y = 4
			for _, row in ipairs(rows) do
				row:ClearAllPoints()
				row:SetPoint("TOPLEFT", card, "TOPLEFT", 4, -y)
				y = y + ROW_H
				local here = row.sub ~= nil and Now() == row.id
				row.opened:SetShown(here)
				row.chev:SetText(here and "v" or (row.sub or row.Go) and ">" or "")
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
		end
		return rows
	end

	-- The four rows.
	local card = Card(4 * ROW_H + 8)
	stack:Add(card, "label", 2)
	local rows = Rows(card, function() return open end, function(id)
		if playing then ns.StopShowMe() StopPlaying() end
		open = id
		Relayout()
	end)
	local function HasLook(key) return function() return LookOn(key) end end
	local pickers = ns.VitalsPickers(kit, Changed)
	local theme = rows.Add("theme", L["Theme"])
	local sub = rows.Sub(theme, 6)
	local themePicker = PickIn(sub, 1, "lowHealthTheme", L["Theme"], pickers.Choices,
		L["The look of the edges; Auto picks one for your class and spec."], HasLook("lowHealthTheme"))
	if themePicker then pickers.Theme(themePicker) end
	SliderIn(sub, 2, "lowHealthStrength", L["Strength"], 0, 100, 5, "%d%%", 100, L["How strong the whole effect is."],
		HasLook("lowHealthStrength"))
	SliderIn(sub, 3, "lowHealthReachAll", L["Reach"], 0, 100, 5, "%d%%", 100,
		L["How far in from the edges the whole effect comes."], HasLook("lowHealthReachAll"))
	Switch(DetailRow(sub, 4, L["Heartbeat"]), "lowHealthPulse", L["Heartbeat"],
		L["The edges throb with a heartbeat that quickens as your health drops."], HasLook("lowHealthPulse"))
	Switch(DetailRow(sub, 5, L["Flash on big hits"]), "lowHealthFlash", L["Flash on big hits"],
		L["The edges flash when you take a big hit."], HasLook("lowHealthFlash"))
	local soundPicker = PickIn(sub, 6, "lowHealthSound", L["Sound"], ns.VitalsSoundChoices,
		L["The sound that plays as your health runs low."], HasLook("lowHealthSound"))
	if soundPicker then pickers.Sound(soundPicker) end

	local function HealthWorks() return PageOn() and HealthOn() end
	local function ManaWorks() return PageOn() and DB()[MANA] end
	local function BreathWorks() return PageOn() and DB()[BREATH] end
	local healthRow = rows.Add("health", L["Health"])
	-- (Health had a switch of its own on its tab till 2026-12-24, over Screen edges: off if either is, on puts both on.)
	Switch(healthRow, "lowHealthEdges", L["Health"], L["The screen's edges close in as your health drops."], nil, {
		get = HealthOn, set = function(on)
			DB().lowHealthEdges = on
			if on then DB()[ns.VITALS_HEALTH_TAB] = true end
		end })
	Range(rows.Sub(healthRow, 2), "lowHealthStart", "lowHealthFull",
		L["The edges start closing in when your health drops below this."],
		L["The edges are all the way in when your health drops to this."], HealthWorks)
	local manaRow, breathRow
	if mana then
		manaRow = rows.Add("mana", L["Mana"])
		Switch(manaRow, MANA, L["Mana"], L["The screen drains as your mana runs out."])
		sub = rows.Sub(manaRow, 4)
		Range(sub, "lowManaVisionStart", "lowManaVisionFull",
			L["The screen starts to drain when your mana drops below this."],
			L["The screen is fully drained when your mana drops to this."], ManaWorks)
		PickIn(sub, 3, "lowManaVisionLook", L["Look"], {
			{ value = "drain", text = L["Drained"], tip = L["Gray-blue: the world's color drains away."] },
			{ value = "cold", text = L["Cold"], tip = L["A cold, deep blue."] },
			{ value = "dusk", text = L["Dusk"], tip = L["A dim, gray-violet dusk."] },
		}, L["How the screen looks as your mana runs out."], HasLook("lowManaVisionLook"))
		SliderIn(sub, 4, "lowManaVisionStrength", L["Strength"], 10, 100, 5, "%d%%", 100,
			L["How strong the veil and the edges are when your mana is out."], HasLook("lowManaVisionStrength"))
	end
	if breath then
		breathRow = rows.Add("breath", L["Breath"])
		Switch(breathRow, BREATH, L["Breath"], L["Under water, the edges close in as your breath runs out."])
		sub = rows.Sub(breathRow, 5)
		Range(sub, "lowBreathStart", "lowBreathFull",
			L["The edges start closing in when your breath drops below this."],
			L["The edges are all the way in when your breath drops to this."], BreathWorks)
		PickIn(sub, 3, "lowBreathLook", L["Look"], {
			{ value = "deep", text = L["Deep"], tip = L["Deep blue water."] },
			{ value = "cold", text = L["Cold"], tip = L["Cold, bright cyan water."] },
			{ value = "murky", text = L["Murky"], tip = L["Dark, green-brown water."] },
		}, L["How the screen looks as your breath runs out under water."], HasLook("lowBreathLook"))
		SliderIn(sub, 4, "lowBreathStrength", L["Strength"], 10, 100, 5, "%d%%", 100,
			L["How strong the edges and the water are when your breath is out."], HasLook("lowBreathStrength"))
		Switch(DetailRow(sub, 5, L["Hide the game's breath bar"]), "lowBreathHideBar", L["Hide the game's breath bar"],
			L["The game's breath bar is hidden while you're under water."], BreathWorks)
	end

	-- + More.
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
	moreBtn:SetScript("OnClick", function() moreOpen = not moreOpen Relayout() end)
	local moreCard = Card(ROW_H)
	moreCard.searchAlways = true
	moreCard.openSection = function() moreOpen = true Relayout() end
	local extra = Rows(moreCard, function() return openMore end, function(id) openMore = id Relayout() end)

	local show = extra.Add("show", L["Show in"])
	do
		local list = { opts = { anyFight = true }, underHeader = true }
		local function Add(works, key, always, label)
			if not works then return end
			list[#list + 1] = { key = key, label = label, alwaysKey = always,
				alwaysOn = function() return DB()[always] end,
				setAlways = function(value) DB()[always] = value Changed() end,
				alwaysTip = L["Shows everywhere, so the other columns don't change anything."],
				apply = Changed }
		end
		Add(true, ROW_KEY, "lowHealthAlways", L["Low health"])
		Add(mana, "vision:lowMana", "lowManaAlways", L["Low mana"])
		Add(breath, "vision:lowBreath", "lowBreathAlways", L["Low breath"])
		local host = extra.Sub(show, nil, ns.GRID_KIT.headingHeight + #list * 24 + 20)
		host.recordAs = content -- (its settings the page's: Reset page, the profiles' lists)
		local top = CreateFrame("Frame", nil, host)
		top:SetSize(1, 1)
		top:SetPoint("TOPLEFT", 14, 2)
		list.labelWidth = 190
		ns.ShowTable(host, top, list, L["Vitals Vision"])
	end
	sub = extra.Sub(extra.Add("calm", L["Strength out of combat"]), 1 + (mana and 1 or 0) + (breath and 1 or 0))
	SliderIn(sub, 1, "lowHealthCalm", L["Health"], 0, 100, 5, "%d%%", 100, L["How strong the edges are out of a fight."],
		HealthWorks)
	if mana then
		SliderIn(sub, 2, "lowManaVisionCalm", L["Mana"], 0, 100, 5, "%d%%", 100, L["How strong it is out of a fight."],
			ManaWorks)
	end
	if breath then
		SliderIn(sub, mana and 3 or 2, "lowBreathCalm", L["Breath"], 0, 100, 5, "%d%%", 100,
			L["How strong it is out of a fight."], BreathWorks)
	end
	sub = extra.Sub(extra.Add("speed", L["How fast"]), 3)
	SliderIn(sub, 1, "lowHealthRamp", L["Ramp up"], 0, 100, 5, "%d%%", 100,
		L["Higher makes the edges close in slowly at first, then faster."], HealthWorks)
	SliderIn(sub, 2, "lowHealthFollow", L["Close in over"], 0, 1, 0.05, "%.2fs", 1,
		L["How fast the edges close in when your health drops."], HealthWorks)
	SliderIn(sub, 3, "lowHealthLiftSpeed", L["Lift speed"], 5, 200, 5, L["%d%% a second"], 100,
		L["How fast the edges lift when you're healed."], HealthWorks)
	sub = extra.Sub(extra.Add("hits", L["Big hits"]), 2)
	local function Flashes() return HealthWorks() and LookOn("lowHealthFlash") and DB().lowHealthFlash end
	SliderIn(sub, 1, "lowHealthFlashHit", L["A big hit takes"], 2, 40, 1, "%d%%", 100,
		L["How much of your health one hit has to take to count as a big hit."], Flashes)
	SliderIn(sub, 2, "lowHealthFlashAdded", L["Or hits adding up to"], 5, 60, 1, "%d%%", 100,
		L["Smaller hits that add up to this much of your health count as a big one."], Flashes)
	if mana then
		local row = extra.Add("manaEdges", L["Mana's dark edges"])
		Switch(row, "lowManaVisionEdges", L["Mana's dark edges"], L["Dark edges close in as your mana runs out."],
			HasLook("lowManaVisionEdges"))
		SliderIn(extra.Sub(row, 1), 1, "lowManaVisionReach", L["Reach"], 10, 50, 1, "%d%%", 100,
			L["How far in from the screen's edges they come."],
			function() return LookOn("lowManaVisionReach") and DB().lowManaVisionEdges end)
	end
	if breath then
		local row = extra.Add("breathEdges", L["Breath's dark edges"])
		Switch(row, "lowBreathEdges", L["Breath's dark edges"], L["Dark edges close in as your breath runs out."],
			HasLook("lowBreathEdges"))
		sub = extra.Sub(row, 3)
		SliderIn(sub, 1, "lowBreathReach", L["Reach"], 10, 50, 1, "%d%%", 100,
			L["How far in from the screen's edges they come."],
			function() return LookOn("lowBreathReach") and DB().lowBreathEdges end)
		Switch(DetailRow(sub, 2, L["Moving water"]), "lowBreathWater", L["Moving water"],
			L["The game's own water art moves in from past the edges."], HasLook("lowBreathWater"))
		Switch(DetailRow(sub, 3, L["Pulse near the end"]), "lowBreathPulse", L["Pulse near the end"],
			L["In your last seconds of breath, the edges surge in on a quickening beat and the screen darkens."], BreathWorks)
	end
	-- (The game's "Do Not Flash Screen at Low Health" (Accessibility): not on a client without it.)
	if ns.GameLowHealthFlashOff() ~= nil then
		Switch(extra.Add("game", L["Replace game's low health flash setting"]), "lowHealthFollowGame",
			L["Replace game's low health flash setting"],
			L["When the game's Do Not Flash Screen at Low Health setting is ticked, the edges don't show."], HealthWorks)
	end
	extra.Add("edit", L["Edit theme"]).Go = function() ns.OpenOptions("Vitals Style") end
	-- (The switches with the rows, not the page's own: Reset page leaves them on or off, as when each was a tab's.)
	ns.resetKeepsSwitches = ns.resetKeepsSwitches or {}
	-- (Health's is two settings, off if either is: both stay. B164.)
	for _, key in ipairs({ ns.VITALS_HEALTH_TAB, "lowHealthEdges", MANA, BREATH }) do
		ns.resetKeepsSwitches[key] = true
		kit.RecordKey(content, key)
	end

	-- What each row says at its right, and which are dimmed.
	function Values()
		local on = PageOn()
		local function Span(start, full)
			return L["%d%% to %d%%"]:format(DB()[start] * 100 + 0.5, DB()[full] * 100 + 0.5)
		end
		local value = DB().lowHealthTheme
		theme.value:SetText(not ns.StyleOn("lowHealthStyle")
			and (DB().lowHealthStyle and L["Style is off"] or L["Its Style page is off"])
			or value == "auto" and pickers.AutoText() or pickers.ThemeName(value))
		healthRow.value:SetText(not HealthOn() and "" or GameSaysNoFlash() and L["Off: the game's no flash setting"]
			or Span("lowHealthStart", "lowHealthFull"))
		if manaRow then
			manaRow.value:SetText(not DB()[MANA] and "" or not ns.ManaVisionHasMana() and L["No mana on this character"]
				or Span("lowManaVisionStart", "lowManaVisionFull"))
		end
		if breathRow then breathRow.value:SetText(DB()[BREATH] and Span("lowBreathStart", "lowBreathFull") or "") end
		for _, list in ipairs({ rows, extra }) do
			for _, row in ipairs(list) do
				row.text:SetFontObject((on or row.Go) and "GameFontHighlight" or "GameFontDisable")
				row.value:SetPoint("RIGHT", row, "RIGHT", row == theme and -36 or -90, 0)
			end
		end
		for row, works in pairs({ [healthRow] = HealthWorks, [manaRow or false] = ManaWorks,
			[breathRow or false] = BreathWorks, [theme] = PageOn }) do
			if row then row.sub:SetAlpha(works() and 1 or 0.45) end
		end
		show.sub:SetAlpha(on and 1 or 0.45)
	end
	function Relayout()
		rows.Layout()
		extra.Layout()
		moreBtn:ClearAllPoints()
		moreBtn:SetPoint("TOPLEFT", card, "BOTTOMLEFT", 0, -10)
		moreBtn.words:SetText((moreOpen and "- " or "+ ") .. L["More"])
		moreCard:SetShown(moreOpen and true or false)
		moreCard:ClearAllPoints()
		moreCard:SetPoint("TOPLEFT", moreBtn, "BOTTOMLEFT", 0, -4)
		kit.Refresh()
		kit.FitContentHeight(content)
	end
	-- (The page's own redraw, with every other control's: a setting changed here or anywhere.)
	picture.Refresh = function() Values() PaintStill() end
	kit.AddControl(picture)
	if eye then ns.ShowMeListen(function() eye:Update() end) end
	content:HookScript("OnHide", function()
		if playing then ns.StopShowMe() StopPlaying() end
	end)
	stack:Continue(card, "label")

	ns.VitalsVisionPageTest = { -- (the tests' reads and clicks)
		Open = function(which) open = which Relayout() end,
		OpenMore = function(on, which) moreOpen, openMore = on and true or false, which Relayout() end,
		Control = function(key) return controls[key] end,
		Play = function() ns.ShowMe("vitals_picture", nil, true) end,
		Drawer = function() return health, mana, breath end,
		State = function()
			return { open = open, more = moreCard:IsShown(), openMore = openMore, height = card:GetHeight(), mode = Mode(),
				playing = playing ~= nil, loop = player:IsShown(), level = health.level, bar = barText:GetText(),
				theme = theme.value:GetText(), health = healthRow.value:GetText(), mana = manaRow and manaRow.value:GetText(),
				breath = breathRow and breathRow.value:GetText(), healthShown = health.frame:IsShown(),
				manaShown = mana and mana.frame:IsShown() or false, breathShown = breath and breath.frame:IsShown() or false }
		end }
	Relayout()
	canvas:SetScript("OnShow", kit.PageShown(Relayout, content))
	end
	ns.LazyPageBody(canvas, "Vitals Vision", MakeBody)
	canvas:Hide()
	kit.RegisterSubpage(canvas, "Vitals Vision")
end
end) -- (ns.Module "visions")
