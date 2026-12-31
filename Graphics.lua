-- Cinematic: Graphics+, the game's graphics settings one by one, past its
-- Graphics menu either way: higher for a better look (denser grass, more
-- distant detail, sharper shadows), lower for a faster game.
--
-- Each is one of the game's own settings (CVars), which it keeps between
-- sessions. A slider changes nothing until it's moved (its value is nil till
-- then, shown as the game's own). Moved and ticked (graphicsPlus<name>On),
-- its value is written, the game's own value noted first (graphicsPlusSaved)
-- and written back when it's unticked, the page's switch goes off or the page
-- is reset, so ticking and unticking compares the two. The Graphics menu
-- rewrites these when it's changed, so after any graphics setting changes
-- they're looked at again, the menu's new value noted and ours put back. The
-- settings are the machine's, not a profile's (see Profiles.lua).
local _, ns = ...
local _, hooksecurefunc, C_Timer = ns.TimedFile("Graphics.lua")

-- min and menu: the least and the most the game's Graphics menu sets (tested
-- on WoW Forever with /cine debug cvars); max: as far as the slider goes (from
-- players' testing: past it there's nothing more to see, or a crash). values:
-- the only ones it takes, in place of a range. also: settings written the
-- same value alongside it, but only ever raised. noMenu: not in the Graphics
-- menu at all. secure: can't change in a fight (it waits). resetToDefault:
-- Reset page puts the game's default back, not just its own. decimals: shown
-- with this many. group: the page's header it goes under (in this order).
-- console: not in the Graphics menu (menu is then the game's default).
-- onOff: a 0/1 setting. perCharacter: one the game keeps for each character
-- (its own config-cache.wtf), not the machine's: its own value noted per
-- character (CinematicCharDB), see Notes below.
ns.GRAPHICS_PLUS = {
	-- (How far away nameplates show, in yards. The game caps it at its own limit. Per character: read
	-- 2026-12-03 from Forever's and retail's WTF, every character its own (41, 45, 60, 100), none in Config.wtf.)
	{ key = "graphicsPlusPlateDistance", cvar = "nameplateMaxDistance", min = 10, menu = 60, max = 100, step = 5,
		group = "Camera and nameplates", noMenu = true, secure = true, resetToDefault = true, perCharacter = true },
	-- (How far out the camera zooms, times the game's base distance. The game caps it at its own limit:
	-- 2.6 on retail, where a higher value reads back as 2.6.)
	{ key = "graphicsPlusZoomMax", cvar = "cameraDistanceMaxZoomFactor", min = 1, menu = 2.6,
		max = (WOW_PROJECT_ID == WOW_PROJECT_MAINLINE) and 2.6 or 4, step = 0.1,
		group = "Camera and nameplates", noMenu = true, decimals = 1 },
	{ key = "graphicsPlusClutter", cvar = "groundEffectDensity", min = 16, menu = 48, max = 256, step = 8,
		group = "Ground clutter" },
	{ key = "graphicsPlusClutterDistance", cvar = "groundEffectDist", min = 40, menu = 320, max = 500, step = 20,
		group = "Ground clutter" },
	-- (Not set by the menu, always 70: where the grass starts thinning out, towards groundEffectDist.)
	{ key = "graphicsPlusClutterFade", cvar = "groundEffectFade", min = 0, menu = 70, max = 500, step = 10,
		group = "Ground clutter" },
	-- (Where the land turns to the flat horizon, and how far anything's drawn: together.)
	{ key = "graphicsPlusView", cvar = "horizonStart", also = { "farclip" },
		min = 400, menu = 4000, max = 24000, step = 400, group = "Land and buildings" },
	-- (The flat far horizon past the land, beyond horizonStart. Console only: menu is its default.)
	{ key = "graphicsPlusHorizon", cvar = "horizonfarclip", min = 1000, menu = 2112, max = 5000, step = 100,
		group = "Land and buildings", console = true },
	{ key = "graphicsPlusTerrain", cvar = "terrainLodDist", min = 200, menu = 650, max = 2000, step = 50,
		group = "Land and buildings" },
	{ key = "graphicsPlusBuildings", cvar = "wmoLodDist", min = 250, menu = 400, max = 2000, step = 50,
		group = "Land and buildings" },
	{ key = "graphicsPlusObjects", cvar = "doodadLodScale", min = 50, menu = 150, max = 300, step = 10,
		group = "Objects and creatures" },
	{ key = "graphicsPlusObjectFade", cvar = "lodObjectFadeScale", min = 50, menu = 150, max = 600, step = 25,
		group = "Objects and creatures" },
	{ key = "graphicsPlusCreatures", cvar = "entityLodDist", min = 5, menu = 10, max = 1000, step = 5,
		group = "Objects and creatures" },
	-- (1536: what the menu's level 5 sets on WoW Forever.)
	{ key = "graphicsPlusShadows", cvar = "shadowTextureSize", min = 512, menu = 2048, max = 4096,
		values = { 512, 1024, 1536, 2048, 4096 }, group = "Shadows" },
	-- The rest are console only, or only partly in the menu: menu is the game's
	-- default (console). onOff: a 0/1 setting, its
	-- slider Off and On.
	{ key = "graphicsPlusSky", cvar = "skyCloudLod", min = 0, menu = 3, max = 3, step = 1,
		group = "Sky and weather", console = true },
	{ key = "graphicsPlusVolumeFog", cvar = "volumeFog", menu = 0, onOff = true,
		group = "Sky and weather", console = true },
	{ key = "graphicsPlusReflections", cvar = "reflectionMode", min = 0, menu = 0, max = 3, step = 1,
		group = "Water", console = true },
	{ key = "graphicsPlusRipples", cvar = "rippleDetail", min = 0, menu = 0, max = 2, step = 1,
		group = "Water", console = true },
	{ key = "graphicsPlusParticles", cvar = "particleMTDensity", min = 10, menu = 20, max = 100, step = 5,
		group = "Effects", console = true },
	{ key = "graphicsPlusGlow", cvar = "ffxGlow", menu = 1, onOff = true, group = "Effects", console = true },
	{ key = "graphicsPlusDeathGrey", cvar = "ffxDeath", menu = 1, onOff = true, group = "Effects", console = true },
	{ key = "graphicsPlusViolence", cvar = "violenceLevel", min = 0, menu = 2, max = 5, step = 1,
		group = "Effects", console = true },
	{ key = "graphicsPlusSharpen", cvar = "ResampleAlwaysSharpen", menu = 1, onOff = true,
		group = "Effects", console = true },
	-- HDR: needs HDR on in the system and monitor. One of the two brightness
	-- modes on, or the picture goes dark; HDRFactor works with peak brightness.
	{ key = "graphicsPlusHDR", cvar = "HDROutput", menu = 0, onOff = true, group = "HDR", console = true },
	{ key = "graphicsPlusHDRPeakMode", cvar = "useHDRPeakBrightness", menu = 0, onOff = true,
		group = "HDR", console = true },
	{ key = "graphicsPlusHDRPeak", cvar = "HDRPeakBrightness", min = 80, menu = 400, max = 2000, step = 10,
		group = "HDR", console = true },
	{ key = "graphicsPlusHDRFactor", cvar = "HDRFactor", min = 0, menu = 2, max = 2, step = 0.1, decimals = 1,
		group = "HDR", console = true },
	{ key = "graphicsPlusHDRPaperMode", cvar = "useHDRBrightness", menu = 0, onOff = true,
		group = "HDR", console = true },
	{ key = "graphicsPlusHDRPaper", cvar = "HDRBrightness", min = 80, menu = 203, max = 1000, step = 1,
		group = "HDR", console = true },
}
-- (A 0/1 setting's slider: two places, Off and On.)
for _, setting in ipairs(ns.GRAPHICS_PLUS) do
	if setting.onOff then
		setting.min, setting.max, setting.values = 0, 1, { 0, 1 }
	end
end

-- (Up to here, the settings, loaded either way: Core.lua's DEFAULTS read them as
-- it loads. The rest, what writes them, only with Atmosphere loaded, Modules.lua;
-- leaving it out puts the game's own values back first: ns.SetModuleWanted.)
ns.Module("atmosphere", function() -- (the rest of this file: only with Atmosphere loaded, Modules.lua)
local writing = false
local borrowed = false -- a setting left alone while another feature has it

local function Exists(cvar)
	return GetCVar(cvar) ~= nil
end
ns.GraphicsPlusExists = Exists

-- by: who wrote it, for /cine debug cvars (Graphics+ unless said).
local function Write(cvar, value, by)
	writing = true
	SetCVar(cvar, value)
	writing = false
	ns.cvarsWrittenBy = ns.cvarsWrittenBy or {}
	ns.cvarsWrittenBy[cvar:lower()] = by or "Graphics+"
end

local function Same(a, b)
	return tonumber(a) ~= nil and tonumber(a) == tonumber(b)
end

-- Where a setting's notes go (graphicsPlusSaved, graphicsPlusWritten): the account's (CinematicDB), or
-- for one the game keeps per character, that character's (CinematicCharDB). Account-wide, a character
-- logging in took its own value for a change by the Graphics menu and noted it over the last one's: ticked
-- on a druid (60), unticked on a mage (41), the druid kept ours for good, or got 41 if unticked there.
local PER_CHAR = {} -- [cvar] = true
for _, setting in ipairs(ns.GRAPHICS_PLUS) do
	if setting.perCharacter then PER_CHAR[setting.cvar] = true end
end
local function Notes(cvar)
	local db, char = ns.db, ns.chardb
	db.graphicsPlusSaved = db.graphicsPlusSaved or {}
	db.graphicsPlusWritten = db.graphicsPlusWritten or {}
	if not (PER_CHAR[cvar] and type(char) == "table") then
		return db.graphicsPlusSaved, db.graphicsPlusWritten
	end
	char.graphicsPlusSaved = char.graphicsPlusSaved or {}
	char.graphicsPlusWritten = char.graphicsPlusWritten or {}
	local saved, written = char.graphicsPlusSaved, char.graphicsPlusWritten
	-- (Noted account-wide before 2026-12-03: taken by a character with no note of its own still holding
	-- what was written, the best known; one never written keeps its own.)
	local old, oldWritten = db.graphicsPlusSaved[cvar], db.graphicsPlusWritten[cvar]
	if saved[cvar] == nil and old ~= nil and oldWritten ~= nil and Same(GetCVar(cvar), oldWritten) then
		saved[cvar], written[cvar] = old, oldWritten
	end
	return saved, written
end

-- Writes a setting as the page says (wanted: nil for the game's own, put
-- back). raiseOnly: only written when above the game's own.
-- graphicsPlusSaved: [cvar] = the game's own value; graphicsPlusWritten:
-- [cvar] = what we wrote, to tell the Graphics menu's changes from ours.
-- The game's own is noted exactly as found, however high: one at the slider's max was
-- taken for a leftover and the menu's most put back, so a player's own grass density of
-- 256 came back as 48 (retail, run q60c3, 2026-12-25).
local function ApplyOne(cvar, wanted, raiseOnly, saved, written)
	if ns.db.savedCVars and ns.db.savedCVars[cvar] ~= nil then
		-- Borrowed for now (idle zoom raising the max zoom): looked at again
		-- once it's put back.
		borrowed = true
		return
	end
	local now = GetCVar(cvar)
	if saved[cvar] ~= nil and not Same(now, written[cvar]) then
		-- Changed since we wrote it (the Graphics menu): that's the game's own now.
		ns.Log("graphics", ("%s changed to %s outside Graphics+"):format(cvar, tostring(now)))
		saved[cvar] = now
	end
	if wanted then
		saved[cvar] = saved[cvar] or now
	end
	if wanted and raiseOnly and wanted <= (tonumber(saved[cvar]) or 0) then
		wanted = nil
	end
	if wanted then
		local text = tostring(wanted)
		if not Same(now, text) then
			ns.Log("graphics", ("%s %s -> %s"):format(cvar, tostring(now), text))
			Write(cvar, text)
		end
		-- (What the game kept: one it caps isn't then taken for a menu change.)
		written[cvar] = GetCVar(cvar)
	elseif saved[cvar] ~= nil then
		if not Same(now, saved[cvar]) then
			ns.Log("graphics", ("%s back to %s"):format(cvar, tostring(saved[cvar])))
			Write(cvar, saved[cvar])
		end
		saved[cvar], written[cvar] = nil, nil
	end
end

function ns.ApplyGraphicsPlus()
	local db = ns.db
	-- (Nor between a reset and its reload: put back, and the notes wiped. Written again there, as a
	-- fight ended say, ours stayed for good: Tools/audits/2026-12-31-reset-no-new-holds.md.)
	if not db or ns.resetUnderWay then return end
	borrowed = false
	for _, setting in ipairs(ns.GRAPHICS_PLUS) do
		if Exists(setting.cvar) and not (setting.secure and InCombatLockdown()) then
			-- (Its tick through the switch tree: off with its tab on the page,
			-- the page, or the Atmosphere hub. Audit 2026-11-22: a tab off did
			-- nothing, only the page's switch was read.)
			-- (And none while Load Atmosphere is unticked, before the reload: put
			-- back then, ns.SetModuleWanted, it must stay back, as after the
			-- reload nothing is here to put it back. Audit 2026-11-25.)
			local wanted = ns.ModuleWanted("atmosphere") and ns.Setting("graphicsPlus")
				and ns.Setting(setting.key .. "On") and db[setting.key] or nil
			local saved, written = Notes(setting.cvar)
			ApplyOne(setting.cvar, wanted, false, saved, written)
			for _, cvar in ipairs(setting.also or {}) do
				if Exists(cvar) then
					saved, written = Notes(cvar)
					ApplyOne(cvar, wanted, true, saved, written)
				end
			end
		end
	end
end

-- Every setting written put back as the game had it, and nothing noted:
-- before Reset Settings / Reset Everything wipe what's saved, which
-- otherwise left ours written for good. (Not in a fight: the reset waits.)
-- (This character's per-character ones too; another character's are put back at its next login, its
-- setting off by then.)
function ns.GraphicsPlusPutBack()
	local db = ns.db
	if not db then return end
	-- (A per-character one noted account-wide before: taken by this character first, if it's holding ours.)
	for cvar in pairs(PER_CHAR) do Notes(cvar) end
	local char = type(ns.chardb) == "table" and ns.chardb or nil
	for _, saved in ipairs({ db.graphicsPlusSaved or {}, char and char.graphicsPlusSaved or {} }) do
		for cvar, value in pairs(saved) do
			if Exists(cvar) and not (PER_CHAR[cvar] and saved == db.graphicsPlusSaved and char)
				and not Same(GetCVar(cvar), value) then
				ns.Log("graphics", ("%s back to %s (reset)"):format(cvar, tostring(value)))
				Write(cvar, value)
			end
		end
	end
	db.graphicsPlusSaved, db.graphicsPlusWritten = {}, {}
	if char then char.graphicsPlusSaved, char.graphicsPlusWritten = {}, {} end
end

-- Reset page: settings marked resetToDefault go back to the game's default
-- (after a fight, for those that can't change in one).
local toDefault = false
local function GameDefault(cvar)
	local GetDefault = (C_CVar and C_CVar.GetCVarDefault) or GetCVarDefault
	return GetDefault and GetDefault(cvar)
end
ns.GraphicsPlusDefault = GameDefault

local function WriteDefaults()
	toDefault = false
	for _, setting in ipairs(ns.GRAPHICS_PLUS) do
		if setting.resetToDefault and Exists(setting.cvar) then
			if setting.secure and InCombatLockdown() then
				toDefault = true
			else
				local default = GameDefault(setting.cvar)
				if default and not Same(GetCVar(setting.cvar), default) then
					ns.Log("graphics", ("%s reset to the game's default %s"):format(setting.cvar, tostring(default)))
					Write(setting.cvar, default)
				end
			end
		end
	end
end
ns.GraphicsPlusResetDefaults = WriteDefaults

-- The game's own value of a setting: as noted while ours is written, else as it stands.
function ns.GraphicsPlusOwn(setting)
	local saved = ns.db and Notes(setting.cvar)
	return saved and saved[setting.cvar] or GetCVar(setting.cvar)
end

-- After a graphics setting changes (the Graphics menu writes several at
-- once), look again once they've settled. Only while something's written.
local WATCHED = {} -- [lowercased cvar] = true
for _, setting in ipairs(ns.GRAPHICS_PLUS) do
	WATCHED[setting.cvar:lower()] = true
	for _, cvar in ipairs(setting.also or {}) do
		WATCHED[cvar:lower()] = true
	end
end
local pending = false
local function Settled()
	pending = false
	ns.ApplyGraphicsPlus()
end
local function Recheck(name)
	if writing or pending or type(name) ~= "string"
		or not (borrowed or (ns.db and ns.db.graphicsPlusSaved and next(ns.db.graphicsPlusSaved))
			or (type(ns.chardb) == "table" and ns.chardb.graphicsPlusSaved and next(ns.chardb.graphicsPlusSaved))) then
		return
	end
	name = name:lower()
	if WATCHED[name] or name:find("^graphics") then
		pending = true
		C_Timer.After(0.5, Settled)
	end
end

if C_CVar and C_CVar.SetCVar then
	hooksecurefunc(C_CVar, "SetCVar", Recheck)
end
hooksecurefunc("SetCVar", Recheck)

local watcher = CreateFrame("Frame")
watcher:RegisterEvent("PLAYER_LOGIN")
watcher:RegisterEvent("PLAYER_REGEN_ENABLED") -- (settings that wait for a fight to end)
watcher:RegisterEvent("CVAR_UPDATE")
watcher:SetScript("OnEvent", ns.Profiled("Graphics+ event", function(_, event, name)
	if event == "PLAYER_REGEN_ENABLED" then
		if toDefault then
			WriteDefaults()
		end
		ns.ApplyGraphicsPlus()
	elseif event == "PLAYER_LOGIN" then
		ns.ApplyGraphicsPlus()
	else
		Recheck(name)
	end
end))

-- View distance in bad weather (the Weather page's Shorter view, one per
-- weather): in CineMode, in rain, snow or a sandstorm with its own on,
-- the view distance comes in from yours towards the Graphics
-- menu's least (View distance 1), by the weather's intensity times the
-- slider: at 100% a downpour or blizzard pulls it right in. It's only ever lowered from
-- yours, never raised past it, and a change you make meanwhile (the Graphics
-- menu, Graphics+) is yours from then on. Yours is kept in savedCVars while
-- it's in (Graphics+ steps aside meanwhile) and put back once the weather
-- clears, under a roof, out of CineMode, or at the next login. One of the
-- game's settings held for our own feature, as the off-screen nameplates are.
do
	local VIEW_FLOOR = { horizonStart = 400, farclip = 400 } -- (the Graphics menu's least)
	local TICK = 1        -- seconds between looks
	local OLD_BLEND = 10  -- seconds to come all the way in, or back out, for a player from before the page's Fade in set it
	local NAME = { rain = "Rain", snow = "Snow", sandstorm = "Sandstorm" } -- (ns.WeatherNow's words)
	local level, writtenLevel = 0, 0 -- how far in it is (0-1), and as last written
	local written = {} -- [cvar] = what we wrote, to tell your changes from ours
	-- The Visual Effects page's Preview (2026-11-23): as a downpour would pull
	-- it in at your slider, in CineMode or not, for a few seconds; straight in
	-- and straight back out (its 10 seconds' blend is too slow to judge by).
	local previewUntil, previewName = 0, "Rain"

	local function Wanted()
		local db = ns.db
		if GetTime() < previewUntil and db and db.enabled then
			return math.min(1, ns.WeatherPart(previewName, "view"))
		end
		-- (Its slider is on the Weather page: the page off, it's off too, as
		-- Visual Effects off was. Audit 2026-11-25, C15.)
		if ns.WeatherPart("Rain", "view") <= 0 and ns.WeatherPart("Snow", "view") <= 0
			and ns.WeatherPart("Sandstorm", "view") <= 0 then return 0 end
		if not (db.enabled and ns.PageSetting("weatherPage") and ns.lastCinematic)
			or (db.weatherHideInFights and InCombatLockdown()) then
			return 0
		end
		local word, intensity = ns.WeatherNow()
		return word and math.min(1, ns.WeatherPart(NAME[word], "view") * intensity) or 0
	end

	local function WriteView(to)
		for cvar, floor in pairs(VIEW_FLOOR) do
			if Exists(cvar) then
				if to > 0 then
					ns.SaveCVar(cvar)
					local own = tonumber(ns.db.savedCVars[cvar]) or floor
					local value = tostring(math.floor(own - (own - math.min(own, floor)) * to + 0.5))
					if not Same(GetCVar(cvar), value) then
						Write(cvar, value, "bad weather view distance")
					end
					written[cvar] = GetCVar(cvar)
				elseif ns.db.savedCVars[cvar] ~= nil then
					ns.RestoreCVar(cvar) -- (Graphics+ then looks again)
					written[cvar] = nil
				end
			end
		end
		ns.Log("graphics", ("bad weather view distance %d%% in: %s"):format(to * 100 + 0.5, table.concat({
			tostring(GetCVar("horizonStart")), tostring(GetCVar("farclip")) }, ", ")))
		writtenLevel = to
	end

	local function Tick()
		if not (ns.db and ns.db.savedCVars) then return end
		-- Changed while it's in, and not by us: that's yours now.
		for cvar, value in pairs(written) do
			local now = GetCVar(cvar)
			if not Same(now, value) then
				ns.Log("graphics", ("%s changed to %s in bad weather: yours now"):format(cvar, tostring(now)))
				ns.db.savedCVars[cvar] = now
				written[cvar] = nil
				writtenLevel = -1 -- (written again from your new one)
			end
		end
		local want = Wanted()
		local step = TICK / (not ns.db.weatherOldFades and ns.WeatherBlendTime and ns.WeatherBlendTime() or OLD_BLEND)
		if previewUntil > 0 then
			level = want -- (a preview, or its end: straight there)
			if GetTime() >= previewUntil then previewUntil = 0 end
		else
			level = want > level and math.min(want, level + step) or math.max(want, level - step)
		end
		if level ~= writtenLevel then
			WriteView(level)
		end
	end
	-- (Its look each second only while it can bring the view in now, or is
	-- still in or bringing it back, or previewing: a ticker for good ran
	-- every second for everyone, the slider at 0 (the default) or the page
	-- off. Audit 2026-11-25, D15.)
	local loopFrame = CreateFrame("Frame", "CinematicRainView")
	ns.FeatureLoop(loopFrame, Tick, function()
		return level > 0 or writtenLevel ~= 0 or next(written) ~= nil or previewUntil > 0 or Wanted() > 0
	end, TICK)

	-- Starts the preview for seconds (default 5), or stops it (seconds 0). name: whose (Rain, Snow or Sandstorm).
	function ns.PreviewRainView(seconds, name)
		previewName = name or "Rain"
		previewUntil = seconds == 0 and (previewUntil > 0 and GetTime() or 0) or GetTime() + (seconds or 5)
		Tick()
		ns.WakeFeatureLoop(loopFrame) -- (Audit 2026-11-25, D15: the look runs on to end it)
	end
	function ns.RainViewPreviewing()
		return GetTime() < previewUntil
	end

	-- For /cine debug viewdist: how far in it is, and how far it's going.
	function ns.RainViewDebug()
		return level, Wanted()
	end
end
end)
