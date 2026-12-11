-- Breath Vision reading a breath timer already running (a /reload under water:
-- ReadRunning at PLAYER_ENTERING_WORLD) and a pause whose flag comes secret
-- (the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-11-breath-secret-read.md):
--   python -I Tools/offline/run.py Tools/offline/breathreadmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/breathreadmatrix.lua --base <ref>
-- Each cell: the first mirror timer's name at the reload (breath, fatigue,
-- secret) and the paused flag it comes with (0, 1, secret), then a
-- MIRROR_TIMER_PAUSE with a paused flag (0, 1, secret). The outcome: a breath
-- timer kept or not after the reload, and its paused state after the pause.
-- The rule: as breathnamematrix.lua has it for the events, a secret name is
-- taken as breath (never compared: that errors in the game); a secret paused
-- flag can't be read, so the timer keeps the paused state it had. (Here a
-- secret is a plain table: comparing it can't error offline; the cells show
-- what's kept.)

local client = arg and arg[1] or "forever"
local SECRET = setmetatable({}, { __tostring = function() return "secret" end })
local running = { name = "BREATH", paused = 0 }
local function Install()
	-- luacheck: push ignore 111 112 113 121 122
	issecretvalue = function(v) return v == SECRET end
	GetMirrorTimerInfo = function(i)
		if i ~= 1 then return nil end
		return running.name, 30000, 60000, -1, running.paused, "Breath"
	end
	GetMirrorTimerProgress = function() return 30000 end
	-- luacheck: pop
end
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
local NAMES = { breath = "BREATH", fatigue = "EXHAUSTION", secret = SECRET }
local FLAGS = { ["0"] = 0, ["1"] = 1, secret = SECRET }

local function Paused(p)
	if p == nil then return "-" end
	return p and "paused" or "running"
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "breath-read",
	fixed = { client = client },
	dims = {
		{ "name", { "breath", "fatigue", "secret" } },
		{ "atload", { "0", "1", "secret" } },
		{ "pause", { "0", "1", "secret" } },
	},
	cell = function(c)
		wow.Fire("MIRROR_TIMER_STOP", "BREATH")
		running.name, running.paused = NAMES[c.name], FLAGS[c.atload]
		if not pcall(wow.Fire, "PLAYER_ENTERING_WORLD", false, true) then return "error at load" end
		local state = ns.BreathVisionState()
		local load = state.timer and ("kept " .. Paused(state.paused)) or "none"
		if not pcall(wow.Fire, "MIRROR_TIMER_PAUSE", "BREATH", FLAGS[c.pause]) then return load .. ", error at pause" end
		state = ns.BreathVisionState()
		return load .. ", then " .. (state.timer and Paused(state.paused) or "none")
	end,
	pins = {
		-- Breath or a secret name at the reload: kept, paused as its flag says.
		{ "name=breath atload=0", "kept running, then -" },
		{ "name=breath atload=0 pause=0", "kept running, then running" },
		{ "name=breath atload=0 pause=1", "kept running, then paused" },
		{ "name=breath atload=0 pause=secret", "kept running, then running" },
		{ "name=breath atload=1 pause=0", "kept paused, then running" },
		{ "name=breath atload=1 pause=1", "kept paused, then paused" },
		{ "name=breath atload=1 pause=secret", "kept paused, then paused" },
		-- (A secret paused flag at the reload: can't be read, so taken as running.)
		{ "name=breath atload=secret pause=0", "kept running, then running" },
		{ "name=breath atload=secret pause=1", "kept running, then paused" },
		{ "name=breath atload=secret pause=secret", "kept running, then running" },
		-- Fatigue: nothing kept, and a pause with nothing kept keeps nothing.
		{ "name=fatigue", "none, then none" },
		-- Secret: as breath.
		{ "name=secret atload=0 pause=0", "kept running, then running" },
		{ "name=secret atload=0 pause=1", "kept running, then paused" },
		{ "name=secret atload=0 pause=secret", "kept running, then running" },
		{ "name=secret atload=1 pause=0", "kept paused, then running" },
		{ "name=secret atload=1 pause=1", "kept paused, then paused" },
		{ "name=secret atload=1 pause=secret", "kept paused, then paused" },
		{ "name=secret atload=secret pause=0", "kept running, then running" },
		{ "name=secret atload=secret pause=1", "kept running, then paused" },
		{ "name=secret atload=secret pause=secret", "kept running, then running" },
	},
})
