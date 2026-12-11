-- Breath Vision's timer events by the timer's name (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-11-breath-secret-name.md):
--   python -I Tools/offline/run.py Tools/offline/breathnamematrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/breathnamematrix.lua --base <ref>
-- A MIRROR_TIMER_START, _PAUSE or _STOP for the breath timer, another timer
-- (fatigue) or one whose name comes secret (the game marks the event's name
-- AllowedWhenUntainted), with a breath timer already kept or none. Each cell:
-- whether a breath timer is kept after it. The rule: breath's own events
-- start and stop it; another timer's leave it as it was; a secret name can't
-- be read, so it's taken as breath (the game's one timer under water).
-- (The fix: the name is checked for a secret before it's compared, as
-- comparing a secret errors in the game; here a secret is a plain table, so
-- the comparison itself can't be shown failing offline, only that nothing
-- else changed.)

local client = arg and arg[1] or "forever"
local SECRET = setmetatable({}, { __tostring = function() return "secret" end })
local function Install()
	-- luacheck: push ignore 111 112 113 121 122
	issecretvalue = function(v) return v == SECRET end
	-- luacheck: pop
end
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
local NAMES = { breath = "BREATH", fatigue = "EXHAUSTION", secret = SECRET }
local EVENTS = { start = "MIRROR_TIMER_START", pause = "MIRROR_TIMER_PAUSE", stop = "MIRROR_TIMER_STOP" }

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "breath-name",
	fixed = { client = client },
	dims = {
		{ "name", { "breath", "fatigue", "secret" } },
		{ "event", { "start", "pause", "stop" } },
		{ "before", { "kept", "none" } },
	},
	cell = function(c)
		wow.Fire("MIRROR_TIMER_STOP", "BREATH")
		if c.before == "kept" then wow.Fire("MIRROR_TIMER_START", "BREATH", 30000, 60000, -1, 0, "Breath") end
		local ok = pcall(wow.Fire, EVENTS[c.event], NAMES[c.name], 20000, 60000, -1, 0, "x")
		if not ok then return "error" end
		return ns.BreathVisionState().timer and "kept" or "none"
	end,
	pins = {
		-- Breath's own: start keeps one, stop clears, pause keeps what was.
		{ "name=breath event=start", "kept" },
		{ "name=breath event=stop", "none" },
		{ "name=breath event=pause before=kept", "kept" },
		{ "name=breath event=pause before=none", "none" },
		-- Another timer leaves it as it was.
		{ "name=fatigue before=kept", "kept" },
		{ "name=fatigue before=none", "none" },
		-- A secret name: taken as breath.
		{ "name=secret event=start", "kept" },
		{ "name=secret event=stop", "none" },
		{ "name=secret event=pause before=kept", "kept" },
		{ "name=secret event=pause before=none", "none" },
	},
})
