-- The update tick's settle hold, every state (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix cards Tools/audits/2026-12-03-settle-hold-end.md
-- and 2026-12-03-settle-hold-whole.md):
--   python -I Tools/offline/run.py Tools/offline/settleholdmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/settleholdmatrix.lua --base <ref>
-- A change starts the full pace for its fades (Core.lua idleTick.Note,
-- NoteEffects, ns.Pace): a hard wake (your target), CineMode coming on, or an
-- effect wanted on or off. In CineMode, standing still, out of a fight.
-- Each cell: the pace (full or quiet) at a moment after it: early (within
-- SETTLE_GRACE), mid (after the grace, within the hold), after (past the
-- hold's end); with something of the tick's second half moving at the grace
-- (atGrace: plates fading then, done after) or not; and at that moment
-- nothing moving, the plates fading (a flag ns.Pace reads only through the
-- hold), or a frame fading (ns.framesSettled: full on its own); the old code
-- (ns.perfOld.settle) or the new.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local now = 1000
-- (Each file on its own, a load error warned, as idletick.lua: a file another
-- session is half way through editing doesn't stop the matrix.)
package.path = "Tools/offline/?.lua;" .. package.path
local wow = dofile("Tools/offline/wow.lua")
wow.Install(client)
local ns = {}
for line in io.lines("Cinematic.toc") do
	line = line:gsub("\r", "")
	if line ~= "" and not line:find("^#") then
		local chunk, err = loadfile((line:gsub("\\", "/")))
		if chunk then
			local ok, runErr = pcall(chunk, "Cinematic", ns)
			if not ok then wow.Warn(line .. ": " .. tostring(runErr)) end
		else
			wow.Warn(line .. ": " .. tostring(err))
		end
	end
end
wow.Fire("ADDON_LOADED", "Cinematic")
wow.Fire("PLAYER_LOGIN")
GetTime = function() return now end
InCombatLockdown = function() return false end
UnitAffectingCombat = function() return false end
UnitIsDeadOrGhost = function() return false end
IsModifierKeyDown = function() return false end
GameTooltip = GameTooltip or {}
GameTooltip.IsShown = function() return false end
-- luacheck: pop
ns.lastCinematic = true
ns.previewRows, ns.layoutFadeUntil, ns.fadeDemo, ns.effectsDemo, ns.plateDemo = nil, nil, nil, nil, nil
ns.playerMoving, ns.stopWhileGliding, ns.framesWake = nil, nil, nil
ns.OnTaxi = function() return false end
ns.IsChatActive = function() return false end
ns.ChatCamImmersive = function() return false end
ns.CursorPosition = function() return 100, 100 end
ns.AnyUnitPartHidden = function() return false end
local idle = ns.idleTick
local settle = idle.Settle()
local grace = idle.SETTLE_GRACE or 0.2
local function Still()
	ns.framesSettled, ns.framesFadeOnly = true, nil
	for _ = 1, 3 do
		pcall(ns.UpdateTint, false, 1, false, false)
		pcall(ns.UpdateLetterbox, false, 1)
	end
	ns.tintPace.busy, ns.letterboxMoving, ns.letterboxDirty = false, false, false
	ns.plates.quiet, ns.plates.rollOnly, ns.plates.seen.at = true, false, now
	ns.musicPace.busy, ns.readyPace.moving, ns.taxiBusy = false, false, false
end
local function Pace(at)
	now = at
	return ns.Pace().quiet and "quiet" or "full"
end
local effectOn = false

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "settle-hold",
	fixed = { client = client },
	dims = {
		{ "change", { "hard", "cine", "effect" } },
		{ "time", { "early", "mid", "after" } },
		{ "atGrace", { "still", "moving" } },
		{ "now", { "none", "plates", "frames" } },
		{ "code", { "new", "old" } },
	},
	cell = function(c)
		ns.perfOld = c.code == "old" and { settle = true } or nil
		-- (Settled: every earlier hold long over, a hard wake's last, as standing still.)
		Still()
		now = now + 100
		idle.Note(now, true, false, "PLAYER_TARGET_CHANGED")
		now = now + 100
		Pace(now)
		local t0 = now + 0.01
		if c.change == "hard" then
			idle.Note(t0, true, false, "PLAYER_TARGET_CHANGED")
		elseif c.change == "cine" then
			idle.Note(t0 - 0.005, false, false, nil)
			idle.Note(t0, true, false, nil) -- (CineMode came on)
		else
			effectOn = not effectOn
			local wanted = {}
			for key, value in pairs(idle.effects) do wanted[key] = value end
			wanted.haze = effectOn -- (one of the grid's effects, its own loop: nothing of the tick's moving)
			idle.NoteEffects(t0, wanted)
		end
		Pace(t0 + 0.02)
		local at = c.time == "early" and t0 + grace / 2 or c.time == "mid" and t0 + grace + (settle - grace) / 2
			or t0 + settle + 0.1
		if c.time ~= "early" then
			-- (Looked at every frame in between, as ns.Pace is.)
			local t = t0 + 0.04
			while t < at - 0.01 do
				ns.plates.quiet = not (c.atGrace == "moving" and t < t0 + grace + 0.05)
				Pace(t)
				t = t + 0.03
			end
		end
		ns.plates.quiet = c.now ~= "plates"
		ns.framesSettled = c.now ~= "frames"
		local out = Pace(at)
		Still()
		ns.perfOld = nil
		return out
	end,
	pins = {
		-- (Within the grace: full, whatever the change.)
		{ "time=early", "full" },
		-- (A frame fading: full on its own, any time.)
		{ "now=frames", "full" },
		-- (Past the hold's end: quiet. A second-half fade starting there is
		-- the second-half fades task's, not the hold's.)
		{ "time=after now=none", "quiet" },
		{ "time=after now=plates", "quiet" },
		-- (The old code: the whole hold.)
		{ "code=old time=mid", "full" },
		-- (After the grace, within the hold, new code: quiet while nothing
		-- moves, full again while something does.)
		{ "code=new time=mid now=none", "quiet" },
		{ "code=new time=mid now=plates", "full" },
		-- (CineMode coming on: its whole hold kept, till fix 2.)
		{ "code=new change=cine time=mid", "full" },
		-- (An effect wanted on or off: no grace of its own, its hold let go
		-- at once with nothing moving (the last hard wake's grace long over).)
		{ "code=new change=effect time=early now=none", "quiet" },
		{ "code=new change=effect time=early now=plates", "full" },
	},
})
