-- What the camera director's rest is handed for one of ours held by its Only
-- if (Camera/Triggers.lua's ns.TriggerGateWatch), every state (the audit kit's
-- matrix, Tools/offline/matrix.lua; fix card Tools/audits/2026-12-09-bad-only-if-watch.md):
--   python -I Tools/offline/run.py Tools/offline/triggergatewatchmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/triggergatewatchmatrix.lua forever --base <ref>
-- A built-in source naming one of ours whose Only if is none, one that can
-- be read but is false now, or one that can't be read. Each cell: the rule
-- text the rest is asked to watch, or "nothing".
-- The rule (the checkup 2026-12-09): the rest watches an Only if that can
-- change; one that can't be read never passes (Gate holds it, "can't be
-- read: fix it on its page"), so nothing to watch: no 1 s look for it.
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local KEY, ID = "matrix:ours", "MatrixT"
local cond
ns.OursTriggerId = function(key) return key == KEY and ID or nil end
ns.TriggerField = function(id, field)
	local value = nil -- (one value always, as the real one: tonumber wants it)
	if id == ID and field == "cond" then value = cond end
	return value
end
ns.RegisterTriggerSource({ id = "matrix", order = 1, Key = function() return KEY end })
local CONDS = { none = nil, false_now = "not indoors", bad = "((( and" }

local version = 0
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "trigger-gate-watch",
	fixed = { client = client },
	dims = { { "only_if", { "none", "false_now", "bad" } } },
	cell = function(c)
		cond = CONDS[c.only_if]
		version = version + 1
		ns.triggerLibVersion = 1000 + version -- (its parts read again)
		ns.PickTrigger({}, function() return nil end) -- (no camera: nothing picked, the last cell's let go)
		ns.PickTrigger({}, function() return "matrixCam" end)
		local asked = {}
		ns.TriggerGateWatch(GetTime(), function(text) asked[#asked + 1] = text end)
		return #asked > 0 and table.concat(asked, " | ") or "nothing"
	end,
	pins = {
		{ "only_if=none", "nothing" },
		{ "only_if=false_now", "not indoors" },
		{ "only_if=bad", "nothing" },
	},
})
ns.UnregisterTriggerSource("matrix")
-- luacheck: pop
