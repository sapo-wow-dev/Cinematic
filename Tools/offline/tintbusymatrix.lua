-- The tint's "busy" flag after a redraw (the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-18-tint-redraw-busy.md):
--   python -I Tools/offline/run.py Tools/offline/tintbusymatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/tintbusymatrix.lua forever --base <ref>
-- Atmosphere/Tint.lua's UpdateTint set pace.busy after EVERY redraw, so the tick's second half ran once
-- more (Core.lua idleTick.RestMovingBesidesPlates reads busy) only to find nothing moved: a drift or
-- clock redraw, a settings change. A fade still needs its every-tick runs.
-- Each cell: the tint settled at full (or at none, for a fade in), one cause arrives, then the tick's
-- second half is modelled: UpdateTint runs once, and again each tick while the tint part says it moves
-- (RestMovingBesidesPlates, as Core's tickRest does), up to 400 ticks of 1/60 s.
-- Outcome: how many UpdateTint runs that took, and the colour drawn at the end.
-- cause: none; drift (the 0.25 s drift redraw due); clock (the time-of-day colour's 20 s refresh due);
-- refresh (a settings change: ns.RefreshTint); fadeIn (CineMode comes on, from nothing); fadeOut
-- (CineMode goes off, from full); vignetteIn (the vignette effect wanted, from nothing).
-- drift: the Drift row on or off. cine: the tint's own CineMode flag the tick passes.
local client = arg and arg[1] or "forever"

-- luacheck: push ignore 111 112 113 121 122 212
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	local E = rawget(_G, "Enum")
	if type(E) ~= "table" then E = {} rawset(_G, "Enum", E) end
	rawset(E, "WeatherType", { None = 0, Rain = 1, Snow = 2, Sandstorm = 3, Miscellaneous = 4 })
end)
local now = 100
GetTime = function() return now end
GetGameTime = function() return 20, 0 end -- (dusk: a fixed time-of-day colour, not white)
-- luacheck: pop

local db = ns.GetDB()
db.tintPage, db.tintStyle, db.styleGeneral, db.visualEffects = true, true, true, true
db.tintPreset, db.tintStrength = "timeofday", 1
db.timeTintStrength, db.weatherTintStrength = 1, 0
db.innGlow = false
ns.effectWanted.inn = false
ns.effectWanted.vignette = true
db.vignette, db.vignetteStrength = true, 1

local idle = ns.idleTick
local STEP = 1 / 60
-- One tick of the second half: the tint part runs.
local function Tick(cine, vignette, dt)
	dt = dt or STEP
	now = now + dt
	ns.UpdateTint(cine, dt, vignette, false)
end
local function Drawn()
	local d = ns.tintDrawn or {}
	local parts = {}
	for _, key in ipairs({ "r", "g", "b", "a" }) do
		parts[#parts + 1] = type(d[key]) == "number" and ("%.3f"):format(d[key]) or "-"
	end
	return table.concat(parts, ",")
end
-- (At rest: ticks while the tint says it moves, then a few quiet seconds' worth of looks.)
local function Settle(cine, vignette)
	for _ = 1, 400 do
		Tick(cine, vignette)
		if not idle.RestMovingBesidesPlates() then break end
	end
	for _ = 1, 3 do Tick(cine, vignette, 0.3) end
	for _ = 1, 400 do
		if not idle.RestMovingBesidesPlates() then break end
		Tick(cine, vignette)
	end
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "tint-busy",
	fixed = { client = client },
	dims = {
		{ "cause", { "none", "drift", "clock", "refresh", "fadeIn", "fadeOut", "vignetteIn" } },
		{ "drift", { "on", "off" } },
	},
	cell = function(c)
		db.tintDrift = c.drift == "on"
		-- (Settled at full, or at none for the causes that start from nothing.)
		local startCine = c.cause ~= "fadeIn"
		local startVignette = c.cause ~= "vignetteIn"
		ns.RefreshTint()
		for _ = 1, 3 do Settle(startCine, startVignette) end
		now = now + 100
		Settle(startCine, startVignette)
		-- (The cause arrives.)
		local cine, vignette = startCine, startVignette
		local dt = STEP
		if c.cause == "drift" then dt = 0.3
		elseif c.cause == "clock" then dt = 21
		elseif c.cause == "refresh" then ns.RefreshTint()
		elseif c.cause == "fadeIn" then cine = true
		elseif c.cause == "fadeOut" then cine = false
		elseif c.cause == "vignetteIn" then vignette = true end
		local runs = 0
		repeat
			Tick(cine, vignette, runs == 0 and dt or STEP)
			runs = runs + 1
		until runs >= 400 or not idle.RestMovingBesidesPlates()
		-- (A look a little later: nothing may have been left half done.)
		-- (The same game time whatever the runs took: the drift's wave reads the clock.)
		now = 5000
		Tick(cine, vignette, 0.3)
		return ("runs=%d drawn=%s"):format(runs, Drawn())
	end,
	pins = {
		-- (Nothing arrives: one look, the colour as it was. Dusk's colour, at full.)
		{ "", "runs=1 drawn=0.780,0.620,0.880,-" },
		-- (A redraw, not a fade: the drift, the clock's refresh, a settings change. One run draws it;
		-- nothing moves after it, so the second half has no reason to run again. The bug: busy was set
		-- by every redraw, one run more each time. The colour is the same either way.)
		{ "cause=drift drift=on", "runs=1 drawn=0.784,0.627,0.882,-" },
		{ "cause=refresh drift=on", "runs=1 drawn=0.784,0.627,0.882,-" },
		-- (A fade keeps its every-tick runs till it is at its end and ends on the same colour as before.
		-- The run after its last step found nothing to do: gone with the same bug, one run fewer.)
		{ "cause=fadeIn drift=on", "runs=91 drawn=0.784,0.626,0.882,-" },
		{ "cause=fadeIn drift=off", "runs=91 drawn=0.780,0.620,0.880,-" },
		{ "cause=fadeOut", "runs=12 drawn=-,-,-,-" },
		{ "cause=vignetteIn drift=on", "runs=91 drawn=0.783,0.626,0.882,-" },
		{ "cause=vignetteIn drift=off", "runs=91 drawn=0.780,0.620,0.880,-" },
	},
})
