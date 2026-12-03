-- The update tick's pace while a part of its second half fades with no hold
-- (the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-03-rest-fades-pace.md):
--   python -I Tools/offline/run.py Tools/offline/restpacematrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/restpacematrix.lua forever --base <ref>
-- The tick's second half (Core.lua tickRest: letterbox, tint, music, plates,
-- ready icons) runs every tick while one of its parts says it moves
-- (idleTick.RestMoving), but the tick itself goes by ns.Pace, which read
-- RestMoving only through a hold (idleTick.Held). A fade no hold covers (a
-- plate added, a ready icon fading in a fight, the death screen after you
-- revive, the tint's inn or weather, music for a camera) stepped once per
-- quiet wait: 0.1 s in CineMode, walking or fights; 1 s out of CineMode with
-- nothing kept outside it (run q8666 measured the parts in game).
-- Each cell: what ns.Pace says a few frames after the part starts, the
-- second half having run once (idleTick.NoteRest, new code), no hold under
-- way: "full", or "quiet <wait>" (seconds the tick waits).
-- part: which flag is up. rollOnly: plates only rolling their timed refresh
-- (10 a second by design). tintRedraw: the tint's drift or clock redraw
-- (busy, not a blend: 93 of them in q8666's 45 s, every 0.25 s by design).
-- letterboxDirty: the bars marked to draw again. where: CineMode standing
-- still, walking, a fight, out of CineMode (off), out of it with Allow
-- outside CineMode's Nameplates (offPlates).
local client = arg and arg[1] or "forever"
-- (Loaded each file on its own, a load error warned, as settleholdmatrix.lua:
-- a file another session is half way through editing doesn't stop it. Inline:
-- audit.py copies only its own harness into the old code's tree.)
-- luacheck: push ignore 111 112 113 121 122
local T = { now = 1000, fight = false }
package.path = "Tools/offline/?.lua;" .. package.path
T.wow = dofile("Tools/offline/wow.lua")
T.wow.Install(client)
T.ns = {}
for line in io.lines("Cinematic.toc") do
	line = line:gsub("\r", "")
	if line ~= "" and not line:find("^#") then
		local chunk, err = loadfile((line:gsub("\\", "/")))
		local ok, runErr = chunk ~= nil, err
		if chunk then ok, runErr = pcall(chunk, "Cinematic", T.ns) end
		if not ok then T.wow.Warn(line .. ": " .. tostring(runErr)) end
	end
end
T.wow.Fire("ADDON_LOADED", "Cinematic")
T.wow.Fire("PLAYER_LOGIN")
GetTime = function() return T.now end
InCombatLockdown = function() return T.fight end
UnitAffectingCombat = function() return T.fight end
UnitIsDeadOrGhost = function() return false end
IsModifierKeyDown = function() return false end
GameTooltip = GameTooltip or {}
GameTooltip.IsShown = function() return false end
-- luacheck: pop
T.ns.previewRows, T.ns.layoutFadeUntil, T.ns.fadeDemo, T.ns.effectsDemo, T.ns.plateDemo = nil, nil, nil, nil, nil
T.ns.framesWake = nil
T.ns.OnTaxi = function() return false end
T.ns.IsChatActive = function() return false end
T.ns.ChatCamImmersive = function() return false end
T.ns.CursorPosition = function() return 100, 100 end
T.ns.AnyUnitPartHidden = function() return false end
function T.Advance(seconds) T.now = T.now + seconds end
function T.SetFight(on) T.fight = on and true or false end
local ns = T.ns
local idle = ns.idleTick
local DeathScreenBusy = ns.DeathScreenBusy
local deathBusy = false
ns.DeathScreenBusy = function() return deathBusy end
-- (Every part at rest, as its last run leaves it; no outside-CineMode effect on.)
local function Still()
	ns.framesSettled, ns.framesFadeOnly = true, nil
	for _ = 1, 3 do
		pcall(ns.UpdateTint, false, 1, false, false)
		pcall(ns.UpdateLetterbox, false, 1)
	end
	ns.tintPace.busy, ns.tintPace.fading, ns.letterboxMoving, ns.letterboxDirty = false, false, false, false
	ns.plates.quiet, ns.plates.rollOnly, ns.plates.seen.at = true, false, T.now
	ns.musicPace.busy, ns.readyPace.moving, ns.taxiBusy = false, false, false
	deathBusy = false
	-- (The second half's run after it: the tick does this, Core.lua's NoteRest. Not in the old code.)
	if idle.NoteRest then idle.NoteRest() end
end
local SET = {
	none = function() end,
	plates = function() ns.plates.quiet = false end,
	rollOnly = function() ns.plates.quiet, ns.plates.rollOnly = false, true end,
	tint = function() ns.tintPace.busy, ns.tintPace.fading = true, true end,
	tintRedraw = function() ns.tintPace.busy = true end,
	deathScreen = function() deathBusy = true end,
	letterbox = function() ns.letterboxMoving = true end,
	letterboxDirty = function() ns.letterboxDirty = true end,
	music = function() ns.musicPace.busy = true end,
	ready = function() ns.readyPace.moving = true end,
}

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "rest-pace",
	fixed = { client = client },
	dims = {
		{ "part", { "none", "plates", "rollOnly", "tint", "tintRedraw", "deathScreen", "letterbox", "letterboxDirty",
			"music", "ready" } },
		{ "where", { "cine", "walk", "fight", "off", "offPlates" } },
		{ "code", { "new", "old" } },
	},
	cell = function(c)
		Still()
		ns.lastCinematic = c.where == "cine" or c.where == "walk" or c.where == "fight"
		ns.playerMoving = c.where == "walk" or nil
		ns.db.outsideCinePlates = c.where == "offPlates" or nil
		-- (No hold: every earlier one long over, the fight begun a while ago.)
		T.SetFight(c.where == "fight")
		T.Advance(100)
		idle.busyUntil, idle.busyHard = 0, nil
		ns.Pace()
		T.Advance(0.2)
		ns.Pace()
		-- (ns.perfOld.restPace: the bench's old code, the pace not reading it.)
		ns.perfOld = c.code == "old" and { restPace = true } or nil
		SET[c.part]()
		if idle.NoteRest then idle.NoteRest() end -- (the second half's run that set it)
		-- (A few frames after it starts: the pace's slow answers asked again too.)
		local p
		for _ = 1, 5 do
			T.Advance(0.03)
			p = ns.Pace()
		end
		local out = p.quiet and ("quiet %.2f"):format(p.wait) or "full"
		ns.perfOld = nil
		Still()
		T.SetFight(false)
		ns.playerMoving, ns.db.outsideCinePlates = nil, nil
		return out
	end,
	pins = {
		-- (A fade moving: the full pace, so it steps every frame.)
		{ "", "full" },
		-- (Nothing moving: quiet, at the place's wait.)
		{ "part=none", "quiet 0.10" },
		{ "part=none where=off", "quiet 1.00" },
		-- (Plates only rolling their timed refresh: 10 a second by design.)
		{ "part=rollOnly", "quiet 0.10" },
		{ "part=rollOnly where=off", "quiet 1.00" },
		-- (A redraw, not a fade: the tint's drift every 0.25 s by design, the bars
		-- marked to draw again. The second half still runs every tick for them.)
		{ "part=tintRedraw", "quiet 0.10" },
		{ "part=tintRedraw where=off", "quiet 1.00" },
		{ "part=letterboxDirty", "quiet 0.10" },
		{ "part=letterboxDirty where=off", "quiet 1.00" },
		-- (The old code, ns.perfOld.restPace: quiet with any of them, as before.)
		{ "code=old", "quiet 0.10" },
		{ "code=old where=off", "quiet 1.00" },
	},
})
ns.DeathScreenBusy = DeathScreenBusy
