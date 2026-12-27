-- On but unchanged costs nothing, for the Atmosphere and its Visions (the
-- audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-03-inert-atmosphere.md; the plan Tools/inert-plan.md):
--   python -I Tools/offline/run.py Tools/offline/inertatmospherematrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/inertatmospherematrix.lua forever --base <ref>
-- The part: the tint's layers (tint, vignette, weather, inn glow, the world
-- map's dim: Atmosphere/Tint.lua), Death Vision's screen (DeathVision.lua),
-- Vitals Vision's health edges (LowHealth.lua) and low mana (ManaVision.lua),
-- Teleport Vision (TeleportVision.lua), the music (Music.lua). Its state:
-- off (its page or switch off), nothing (on, with nothing in it that draws:
-- a strength 0, the edges unticked, an empty Show in row, no cast, the
-- music's row on everywhere) or picked (one thing in it that acts). CineMode
-- on or off (Allow outside CineMode off). (The part left out: Tools/sim/inert.py.)
-- Each cell: cost=<what ran> seen=<what shows>. The rule (the user,
-- 2026-12-03): off and nothing cost nothing; picked works as before.
local client = arg and arg[1] or "forever"
local now = 1000
local count = {}
local function Count(name) count[name] = (count[name] or 0) + 1 end
local tintTextures, teleFrames, timers = {}, {}, {}
local cvars = { Sound_MusicVolume = "0.55", Sound_EnableMusic = "1" }
local health, mana, maxMana = 300, 100, 1000
-- (The profiler's ns.TimedFile, Modules.lua, sits between a file and the
-- game: its CreateFrame one stack level more, its C_Timer a tail call (the
-- caller gone from the stack) and a function it wraps keeps the file's
-- own as its upvalue fn. Skipped, 2026-12-03: every lookup came up empty.)
local function Skipped(source)
	return source:find("Modules%.lua$") or source:find("Profiler%.lua$") or source == "=(tail call)"
end
local function Source(level)
	for at = level, level + 6 do
		local info = debug.getinfo(at, "S")
		if not info then break end
		if not Skipped(tostring(info.source)) then return tostring(info.source) end
	end
	return ""
end
-- (A timer's file: by its function, unwrapped.)
local function FnSource(fn)
	for _ = 1, 4 do
		if type(fn) ~= "function" then break end
		local source = tostring(debug.getinfo(fn, "S").source)
		if not Skipped(source) then return source end
		local inner
		for i = 1, 30 do
			local name, value = debug.getupvalue(fn, i)
			if not name then break end
			if name == "fn" and type(value) == "function" then inner = value end
		end
		fn = inner
	end
	return ""
end
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(stand)
	-- luacheck: push ignore 111 112 113 121 122
	GetTime = function() return now end
	GetGameTime = function() return 20, 30 end
	GetRealZoneText = function() Count("zone") return "Duskwood" end
	GetSubZoneText = function() Count("zone") return "Darkshire" end
	IsIndoors = function() Count("indoors") return false end
	-- (The game's weather kinds, numbers: the stand-in's catch-all isn't one.)
	local enum = rawget(_G, "Enum")
	Enum = setmetatable({ WeatherType = { Rain = 1, Snow = 2, Sandstorm = 3, Miscellaneous = 4 } },
		{ __index = function(_, key) return enum and enum[key] end })
	C_Weather = { GetCurrentWeather = function() Count("weather") return { type = 1, intensity = 1 } end }
	UnitIsGhost = function() Count("ghost") return false end
	UnitIsDead = function() return false end
	UnitIsDeadOrGhost = function() return false end
	UnitPosition = function() Count("position") return 0, 0, 0, 0 end
	UnitHealth = function() return health end
	UnitHealthMax = function() return 1000 end
	UnitPower = function() return mana end
	UnitPowerMax = function() return maxMana end
	UnitAffectingCombat = function() return false end
	InCombatLockdown = function() return false end
	C_CurveUtil = nil
	GetCVar = function(name) Count("cvar") return cvars[name] or "0" end
	SetCVar = function(name, value) cvars[name] = tostring(value) end
	C_CVar = { GetCVar = GetCVar, SetCVar = SetCVar, GetCVarDefault = function() return "0.4" end }
	C_Timer.After = function(_, fn)
		if FnSource(fn):find("TeleportVision", 1, true) then timers[#timers + 1] = fn end
	end
	local Methods = stand.Methods
	local MakeTexture = Methods.CreateTexture
	Methods.CreateTexture = function(self, ...)
		local texture = MakeTexture(self, ...)
		if Source(3):find("Tint.lua", 1, true) then tintTextures[#tintTextures + 1] = texture end
		return texture
	end
	local Create = CreateFrame
	CreateFrame = function(...)
		local frame = Create(...)
		if Source(3):find("TeleportVision", 1, true) then teleFrames[#teleFrames + 1] = frame end
		return frame
	end
	-- luacheck: pop
end)
local db = ns.db
-- (The stand-in's frames don't keep their alpha: the cast bar's and tooltip's here.)
local alpha = { tip = 1, bar = 1 }
rawset(GameTooltip, "SetAlpha", function(_, a) alpha.tip = a end)
local castBar = _G.PlayerCastingBarFrame or CreateFrame("StatusBar", "PlayerCastingBarFrame", UIParent)
rawset(castBar, "SetAlpha", function(_, a) alpha.bar = a end)

local function Visible(region)
	while region do
		if region.IsShown and not region:IsShown() then return false end
		region = region:GetParent()
	end
	return true
end
-- (Which file a frame's script is from, through its wrappers' upvalues.)
local function From(fn, file)
	local seen = {}
	local function Walk(f, depth)
		if depth > 6 or seen[f] or type(f) ~= "function" then return false end
		seen[f] = true
		local info = debug.getinfo(f, "S")
		if info and info.source and info.source:find(file, 1, true) then return true end
		for i = 1, 60 do
			local name, value = debug.getupvalue(f, i)
			if not name then break end
			if Walk(value, depth + 1) then return true end
			if type(value) == "table" and Walk(rawget(value, "run"), depth + 1) then return true end
		end
		return false
	end
	return Walk(fn, 0)
end
local function LoopOn(file)
	for _, frame in ipairs(wow.frames) do
		local update = frame._scripts and frame._scripts.OnUpdate
		-- (A hidden frame's update loop doesn't run.)
		if update and frame:IsShown() and From(update, file) then return frame, update end
	end
end
local function EventsFrame(file)
	for _, frame in ipairs(wow.frames) do
		local onEvent = frame._scripts and frame._scripts.OnEvent
		if onEvent and frame._events.PLAYER_DEAD and From(onEvent, file) then return frame end
	end
end
-- (Vitals' driver: the frame whose update loop reads WantedTheme, LowHealth.lua's Update.)
local function VitalsDriver()
	for _, frame in ipairs(wow.frames) do
		local update = frame._scripts and frame._scripts.OnUpdate
		if update and From(update, "LowHealth.lua") then
			local seen = {}
			local function Calls(f, depth)
				if depth > 6 or seen[f] or type(f) ~= "function" then return false end
				seen[f] = true
				for i = 1, 60 do
					local name, value = debug.getupvalue(f, i)
					if not name then break end
					if name == "WantedTheme" then return true end
					if Calls(value, depth + 1) then return true end
				end
				return false
			end
			if Calls(update, 0) then return frame end
		end
	end
end
local healthEvents, manaEvents = EventsFrame("LowHealth.lua"), EventsFrame("ManaVision.lua")

-- Settings written by hand: every kept answer asked again (Core.lua's
-- ns.SettingsGate; none on the old code), then each part's own refresh.
local function Settled()
	if ns.BumpSettings then ns.BumpSettings() end
	if ns.RefreshLowHealth then pcall(ns.RefreshLowHealth) end
	if ns.RefreshManaVision then pcall(ns.RefreshManaVision) end
end

-- Everything off: the cell's own part set after.
local function Baseline()
	db.enabled, db.visualEffects, db.visionsAll = true, true, true
	db.tintPreset, db.tintStrength, db.zonePresets, db.zoneTintStrength = "zonetime", 0, {}, {}
	db.vignette, db.vignetteStrength = false, 0
	db.weatherRainOn, db.weatherRainTint, db.weatherRainTintStrength = false, false, 0
	db.weatherTint, db.weatherTintStrength = false, 0 -- (the names up to v2.1.74, so a run against it compares)
	db.innGlow, db.innGlowAmount, db.mapDim = false, 0, 0
	db.deathScreen, ns.deathVisionTest = false, nil
	db.lowHealth, db[ns.VITALS_HEALTH_TAB], db.lowHealthEdges, db.lowHealthAlways = false, false, false, true
	db.outsideCineVitals, db.outsideCineTeleport = false, false
	db.lowHealthFollowGame = false
	if ns.VITALS_MANA_TAB then db[ns.VITALS_MANA_TAB] = false end
	db.lowManaAlways = true
	db.teleportVision, db.teleportVisionHideCast, db.teleportVisionFadeTooltip = false, true, true
	db.musicInCinematic, db.musicAlways, db.musicPauseWhenMoving = false, true, false
	if ns.StopManaVisionTest then pcall(ns.StopManaVisionTest) end
	if ns.StopLowHealthTest then pcall(ns.StopLowHealthTest) end
	ns.departCast = nil
	health, mana, maxMana = 300, 100, 1000
end

-- The tint's step as Core's tick makes it, every 1/20 s for seconds (each
-- layer wanted as its Show in row and page say: on, in CineMode).
local function TintTicks(seconds, want)
	ns.effectWanted = ns.effectWanted or {}
	ns.effectWanted.inn = want.inn
	for _ = 1, math.floor(seconds * 20 + 0.5) do
		now = now + 0.05
		pcall(ns.UpdateTint, want.tint, 0.05, want.vignette, want.weather)
	end
end
local function TintSeen()
	local shown = 0
	for _, texture in ipairs(tintTextures) do
		if Visible(texture) then shown = shown + 1 end
	end
	local map = ns.mapDim and ns.mapDim.level and ns.mapDim.level > 0 and (db.mapDim or 0) > 0
	return ("drawn=%d%s"):format(shown, map and " map=dim" or "")
end
local function Garbage(fn)
	collectgarbage("collect")
	collectgarbage("stop")
	local before = collectgarbage("count")
	fn()
	local after = collectgarbage("count")
	collectgarbage("restart")
	return after - before > 0.05
end

-- (Core's tick says which of the tint's parts may draw, since 2026-12-26: all of them here, "want" is this test's.)
if ns.tintGate then ns.tintGate.time, ns.tintGate.zone, ns.tintGate.color = true, true, true end
local TINT = {
	tint = function(state) db.tintPreset, db.tintStrength = "night", state == "picked" and 1 or 0 end,
	vignette = function(state) db.vignette, db.vignetteStrength = true, state == "picked" and 0.3 or 0 end,
	weather = function(state)
		db.weatherRainOn, db.weatherRainTint, db.weatherRainTintStrength = true, true, state == "picked" and 0.5 or 0
		db.weatherTint, db.weatherTintStrength = true, db.weatherRainTintStrength
	end,
	inn = function(state) db.innGlow, db.innGlowAmount = true, state == "picked" and 0.05 or 0 end,
	map = function(state) db.mapDim = state == "picked" and 0.5 or 0 end,
}
local PARTS = {}
for layer, Set in pairs(TINT) do
	PARTS[layer] = function(c)
		-- (Time of day and Zones on, as they are for who had them: off for new installs since 2026-12-26.)
		db.tintPage, db.tintStyle = true, true
		if c.state ~= "off" then Set(c.state) end
		Settled()
		-- (Wanted: the page on, in CineMode. Off, or out of CineMode: not.)
		local on = c.state ~= "off" and c.cine == "on"
		local want = { tint = on, vignette = on, weather = on, inn = on }
		TintTicks(3, want) -- (settled: faded in or out)
		count = {}
		local garbage = Garbage(function() TintTicks(2, want) end)
		local reads = (count.zone or 0) + (count.weather or 0) + (count.indoors or 0)
		local seen = TintSeen()
		-- (Put away for the next cell: nothing wanted, settled.)
		Baseline()
		Settled()
		TintTicks(3, {})
		return ("cost=%s%s seen=%s"):format(reads > 0 and "reads" or "none", garbage and "+garbage" or "", seen)
	end
end
function PARTS.death(c)
	db.deathScreen = c.state ~= "off"
	ns.lastCinematic = c.cine == "on" or nil
	Settled()
	if c.state == "picked" and ns.TestDeathVision then ns.TestDeathVision() end
	count = {}
	for _ = 1, 40 do
		now = now + 0.05
		pcall(ns.UpdateDeathVision, 0.05)
	end
	local frame = ns.DeathScreenFrame and ns.DeathScreenFrame()
	local seen = frame and frame:IsShown() and "screen" or "none"
	ns.deathVisionTest = nil
	db.deathScreen = false
	for _ = 1, 100 do now = now + 0.05 pcall(ns.UpdateDeathVision, 0.05) end
	return ("cost=%s seen=%s"):format(((count.ghost or 0) + (count.position or 0)) > 0 and "reads" or "none", seen)
end
function PARTS.vitals(c)
	db.lowHealth = c.state ~= "off"
	db[ns.VITALS_HEALTH_TAB] = true
	db.lowHealthEdges = c.state == "picked"
	db.outsideCineVitals = false
	ns.lastCinematic = c.cine == "on" or nil
	Settled()
	if healthEvents and healthEvents._events.PLAYER_ENTERING_WORLD then
		pcall(healthEvents._scripts.OnEvent, healthEvents, "PLAYER_ENTERING_WORLD")
	end
	local listened = healthEvents and healthEvents._events.UNIT_HEALTH and "events" or nil
	-- (A hit: what it wakes, then a second of its loop.)
	local driver = VitalsDriver()
	local woke = false
	if healthEvents then
		if driver then driver:Hide() end
		pcall(healthEvents._scripts.OnEvent, healthEvents, "UNIT_HEALTH", "player")
		woke = driver ~= nil and driver:IsShown()
		for _ = 1, 30 do
			now = now + 1 / 30
			if driver and driver:IsShown() then pcall(driver._scripts.OnUpdate, driver, 1 / 30) end
		end
	end
	local seen = ns.VitalsVisionActive and ns.VitalsVisionActive() and "edges" or "none"
	local cost = { listened, woke and "woke" or nil }
	return ("cost=%s seen=%s"):format(#cost > 0 and table.concat(cost, "+") or "none", seen)
end
function PARTS.mana(c)
	db.lowHealth = true
	db[ns.VITALS_MANA_TAB] = c.state ~= "off"
	db.lowManaAlways = c.state == "picked"
	db.outsideCineVitals = false
	ns.lastCinematic = c.cine == "on" or nil
	Settled()
	if manaEvents and manaEvents._events.PLAYER_ENTERING_WORLD then
		pcall(manaEvents._scripts.OnEvent, manaEvents, "PLAYER_ENTERING_WORLD")
	end
	ns.SyncFeatureLoops()
	local cost = {}
	if manaEvents and manaEvents._events.UNIT_POWER_UPDATE then cost[#cost + 1] = "events" end
	if LoopOn("ManaVision.lua") then cost[#cost + 1] = "loop" end
	local state = ns.ManaVisionState and ns.ManaVisionState() or {}
	db[ns.VITALS_MANA_TAB] = false
	Settled()
	ns.SyncFeatureLoops()
	return ("cost=%s seen=%s"):format(#cost > 0 and table.concat(cost, "+") or "none", state.shown and "veil" or "none")
end
local function TeleRun(seconds)
	ns.SyncFeatureLoops()
	for _ = 1, math.floor(seconds * 10 + 0.5) do
		now = now + 0.1
		local due = timers
		timers = {}
		for _, fn in ipairs(due) do pcall(fn) end
		for _, frame in ipairs(teleFrames) do
			local update = frame._scripts and frame._scripts.OnUpdate
			if update then pcall(update, frame, 0.1) end
		end
	end
end
-- (Each spell its own name: one name for all made any cast a Hearthstone's, DepartCast.lua's DepartEvent.)
local SPELLS = { [133] = "Fireball", [8690] = "Hearthstone", [3561] = "Teleport: Stormwind" }
local function SpellName(id) return SPELLS[id] or "Spell " .. tostring(id) end
-- luacheck: push ignore 121 122
GetSpellInfo = SpellName
if rawget(_G, "C_Spell") then C_Spell.GetSpellName = SpellName else C_Spell = { GetSpellName = SpellName } end
-- luacheck: pop
function PARTS.teleport(c)
	alpha.tip, alpha.bar = 1, 1
	db.teleportVision = c.state ~= "off"
	ns.lastCinematic = c.cine == "on" or nil
	Settled()
	TeleRun(0.5)
	-- (A cast of anything: what the cast's events set off.)
	timers = {}
	local fns = {}
	for _ = 1, 2 do
		wow.Fire("UNIT_SPELLCAST_START", "player", "guid", 133)
		for _, fn in ipairs(timers) do fns[fn] = true end
		wow.Fire("UNIT_SPELLCAST_STOP", "player", "guid", 133)
		for _, fn in ipairs(timers) do fns[fn] = true end
	end
	local made, timed = 0, #timers > 0
	for _ in pairs(fns) do made = made + 1 end
	TeleRun(0.5)
	local cost = {}
	if timed then cost[#cost + 1] = "timer" end
	if made > 1 then cost[#cost + 1] = "closures" end
	if LoopOn("TeleportVision.lua") then cost[#cost + 1] = "loop" end
	local seen
	if c.state == "picked" then
		-- (A Hearthstone: 2 s in.)
		alpha.tip, alpha.bar = 1, 1
		wow.Fire("UNIT_SPELLCAST_START", "player", "guid", 8690)
		ns.departCast = { kind = "hearth", startAt = now, endsAt = now + 10 }
		TeleRun(2)
		seen = ("portal=%s bar=%s"):format(ns.TeleportVisionShown() and "shown" or "hidden",
			alpha.bar < 1 and "faded" or "full")
		ns.departCast.done, ns.departCast.doneAt = "cancelled", now
		TeleRun(3)
	else
		seen = ("portal=%s bar=%s"):format(ns.TeleportVisionShown() and "shown" or "hidden",
			alpha.bar < 1 and "faded" or "full")
	end
	ns.departCast = nil
	db.teleportVision = false
	Settled()
	TeleRun(1)
	return ("cost=%s seen=%s"):format(#cost > 0 and table.concat(cost, "+") or "none", seen)
end
function PARTS.music(c)
	db.musicInCinematic = c.state ~= "off"
	-- (Nothing: its row on everywhere. Picked: a row that stops your music
	-- out of fights, Out of combat unticked.)
	db.musicAlways = c.state ~= "picked"
	if c.state == "picked" then
		db.cineShow = db.cineShow or {}
		db.cineShow.music = false
	end
	ns.lastCinematic = c.cine == "on" or nil
	-- (No camera running: the stand-in's says flight.)
	local CameraMode, QuestCamActive = ns.CameraMode, ns.QuestCamActive
	ns.CameraMode, ns.QuestCamActive = function() return nil end, function() return false end
	Settled()
	local rowAsks = 0
	local RowOnNow = ns.RowOnNow
	ns.RowOnNow = function(key, ...)
		if key == "music" then rowAsks = rowAsks + 1 end
		return RowOnNow(key, ...)
	end
	for _ = 1, 20 do now = now + 0.05 pcall(ns.UpdateMusic, c.cine == "on", 0.05) end -- (settled)
	count, rowAsks = {}, 0
	for _ = 1, 40 do now = now + 0.05 pcall(ns.UpdateMusic, c.cine == "on", 0.05) end
	ns.RowOnNow = RowOnNow
	ns.CameraMode, ns.QuestCamActive = CameraMode, QuestCamActive
	local cost = {}
	if rowAsks > 0 then cost[#cost + 1] = "row" end
	if (count.cvar or 0) > 0 then cost[#cost + 1] = "reads" end
	local seen = ("music=%s volume=%s"):format(cvars.Sound_EnableMusic, cvars.Sound_MusicVolume)
	-- (Put back: your music on, at your volume, nothing held.)
	db.musicInCinematic, db.musicAlways = false, true
	if ns.StopMusicNow then pcall(ns.StopMusicNow) end
	if ns.StopCombatMusicNow then pcall(ns.StopCombatMusicNow) end
	if db.savedCVars then db.savedCVars.Sound_MusicVolume, db.savedCVars.Sound_EnableMusic = nil, nil end
	cvars.Sound_MusicVolume, cvars.Sound_EnableMusic = "0.55", "1"
	Settled()
	for _ = 1, 20 do now = now + 0.05 pcall(ns.UpdateMusic, false, 0.05) end
	return ("cost=%s seen=%s"):format(#cost > 0 and table.concat(cost, "+") or "none", seen)
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "inert-atmosphere",
	fixed = { client = client },
	dims = {
		{ "part", { "tint", "vignette", "weather", "inn", "map", "death", "vitals", "mana", "teleport", "music" } },
		{ "state", { "off", "nothing", "picked" } },
		{ "cine", { "on", "off" } },
	},
	cell = function(c)
		Baseline()
		Settled()
		return PARTS[c.part](c)
	end,
	pins = {
		-- (Off, or nothing picked, or out of CineMode: nothing runs, nothing shows.)
		{ "", "cost=none seen=drawn=0" },
		-- (The tint's layers picked, in CineMode: drawn, their inputs read, its colours made.)
		-- (Tint and the map's dim: no garbage a redraw since the /perf garbage
		-- work in Tint.lua (shared NO_TINT, scratch tables, GradeTint). Expectation
		-- changed, OK'd by the user 2026-12-03: reads+garbage -> reads.)
		{ "part=tint state=picked cine=on", "cost=reads seen=drawn=1" },
		{ "part=vignette state=picked cine=on", "cost=reads+garbage seen=drawn=8" },
		{ "part=weather state=picked cine=on", "cost=reads+garbage seen=drawn=1" },
		{ "part=inn state=picked cine=on", "cost=reads+garbage seen=drawn=1" },
		{ "part=map state=picked cine=on", "cost=reads seen=drawn=0 map=dim" },
		-- (Death Vision: off, nothing read; its page on, the screen looks for
		-- your body; its Test shows it, in CineMode or not.)
		{ "part=death", "cost=none seen=none" },
		{ "part=death state=nothing", "cost=reads seen=none" },
		{ "part=death state=picked", "cost=reads seen=screen" },
		-- (Vitals: Screen edges ticked, its health events kept; a hit wakes it,
		-- the edges show at 30% health in CineMode. Out of it the hit still
		-- wakes it, to let the edges up from before go.)
		{ "part=vitals", "cost=none seen=none" },
		{ "part=vitals state=picked", "cost=events+woke seen=none" },
		{ "part=vitals state=picked cine=on", "cost=events+woke seen=edges" },
		-- (Low mana: its row on, its power events kept; its loop and veil in CineMode.)
		{ "part=mana", "cost=none seen=none" },
		{ "part=mana state=picked", "cost=events seen=none" },
		{ "part=mana state=picked cine=on", "cost=events+loop seen=veil" },
		-- (Teleport Vision: on, a cast asks its loop next frame (one function,
		-- made once); the portal and the faded cast bar while one plays.)
		{ "part=teleport", "cost=none seen=portal=hidden bar=full" },
		{ "part=teleport cine=on", "cost=timer seen=portal=hidden bar=full" },
		{ "part=teleport state=off", "cost=none seen=portal=hidden bar=full" },
		{ "part=teleport state=picked cine=on", "cost=timer seen=portal=shown bar=faded" },
		-- (Music: the page off, nothing read; on with its row on everywhere,
		-- only your volume kept as yours; a row that stops it asks its facts.)
		{ "part=music", "cost=none seen=music=1 volume=0.55" },
		{ "part=music state=nothing", "cost=reads seen=music=1 volume=0.55" },
		{ "part=music state=picked", "cost=row+reads seen=music=0 volume=0.550" },
	},
})
